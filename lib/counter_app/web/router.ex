defmodule CounterApp.Web.Router do
  use Plug.Router

  plug(Plug.Logger)
  plug(Plug.Parsers, parsers: [:json], pass: ["application/json"], json_decoder: Jason)

  plug(:match)
  plug(:dispatch)

  get "/health" do
    send_resp(conn, 200, Jason.encode!(%{status: "OK", timestamp: DateTime.utc_now()}))
  end

  get "/counter" do
    value = CounterApp.Counter.current()
    send_json(conn, 200, %{value: value})
  end

  post "/counter/increment" do
    new_value = CounterApp.Counter.increment()
    send_json(conn, 200, %{value: new_value, operation: "increment"})
  end

  post "/counter/decrement" do
    new_value = CounterApp.Counter.decrement()
    send_json(conn, 200, %{value: new_value, operation: "decremented"})
  end

  post "/counter/reset" do
    CounterApp.Counter.reset()
    send_json(conn, 200, %{value: 0, operation: "reset"})
  end

  post "/counter/add" do
    case conn.body_params do
      %{"value" => value} when is_integer(value) ->
        new_value = CounterApp.Counter.add(value)
        send_json(conn, 200, %{value: new_value, operation: "added", amount: value})

      _ ->
        send_json(conn, 400, %{error: "Invalid value, must be integer"})
    end
  end

  get "/counter/stats" do
    stats = CounterApp.Counter.stats()
    send_json(conn, 200, stats)
  end

  get "/tasks/:user" do
    case CounterApp.TaskManager.get_user_tasks(user) do
      {:ok, tasks, stats} ->
        send_json(conn, 200, %{user: user, tasks: tasks, stats: stats})

      _ ->
        send_json(conn, 404, %{error: "User not found"})
    end
  end

  # Task Manager routes
  post "/tasks/:user_id" do
    IO.inspect(conn.body_params, label: "DEBUG BODY_PARAMS")

    user_id = String.to_integer(user_id)

    case conn.body_params do
      %{"description" => description} when is_binary(description) and description != "" ->
        case CounterApp.TaskManager.add_task(user_id, String.trim(description)) do
          {:ok, task_id} ->
            CounterApp.Counter.increment_user(user_id)
            send_json(conn, 201, %{task_id: task_id, status: "created", user_id: user_id})

          _ ->
            send_json(conn, 500, %{error: "Failed to create task"})
        end

      _ ->
        send_json(conn, 400, %{error: "Description is required and must be a non-empty string"})
    end
  end

  put "/tasks/:user/:task_id/complete" do
    task_id = String.to_integer(task_id)

    case CounterApp.TaskManager.complete_task(user, task_id) do
      {:ok, :task_completed} ->
        send_json(conn, 200, %{status: "completed"})

      {:error, :task_not_found} ->
        send_json(conn, 404, %{error: "Task not found"})

      {:error, :task_already_completed} ->
        send_json(conn, 400, %{error: "Task already completed"})

      {:error, :user_not_found} ->
        send_json(conn, 404, %{error: "User not found"})
    end
  end

  get "/tasks" do
    users = CounterApp.TaskManager.list_all_users()
    send_json(conn, 200, %{users: users})
  end

  delete "/tasks/:user" do
    case CounterApp.TaskManager.delete_user(user) do
      {:ok, :user_deleted} ->
        send_json(conn, 200, %{status: "user deleted"})

      _ ->
        send_json(conn, 500, %{error: "Failed to delete user"})
    end
  end

  get "/users/:user_id/stats" do
    user_id = String.to_integer(user_id)

    case CounterApp.Counter.get_user_stats(user_id) do
      stats when is_map(stats) -> send_json(conn, 200, stats)
      _ -> send_json(conn, 500, %{error: "Could not fetch user stats"})
    end
  end

  get "/debug/sharding" do
    counters = Supervisor.which_children(CounterApp.ShardedSupervisor)

    shard_info =
      Enum.map(counters, fn {id, pid, _type, _modules} ->
        %{
          shard_id: id,
          pid: inspect(pid),
          alive: Process.alive?(pid)
        }
      end)

    send_json(conn, 200, %{
      total_shards: length(counters),
      shards: shard_info
    })
  end

  # Fallback route
  match _ do
    send_resp(conn, 404, "Not Found")
  end

  defp send_json(conn, status, data) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(data))
  end
end
