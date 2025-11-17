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
  post "/tasks/:user" do
    IO.inspect("=== DEBUG ===", label: "DEBUG START")
    IO.inspect(conn.body_params, label: "BODY_PARAMS")
    IO.inspect(conn.req_headers, label: "HEADERS")

    case conn.body_params do
      %{"description" => description} when is_binary(description) ->
        IO.inspect("Description received: #{description}", label: "DEBUG")

        # Remove espaços em branco e verifica se não está vazio
        trimmed_description = String.trim(description)

        if String.length(trimmed_description) > 0 do
          case CounterApp.TaskManager.add_task(user, trimmed_description) do
            {:ok, task_id} ->
              send_json(conn, 201, %{task_id: task_id, status: "created"})

            _ ->
              send_json(conn, 500, %{error: "Failed to create task"})
          end
        else
          send_json(conn, 400, %{error: "Description cannot be empty"})
        end

      %{"description" => _} ->
        IO.inspect("Falling to default case", label: "DEBUG")

        send_json(conn, 400, %{error: "Description must be a string"})

      _ ->
        send_json(conn, 400, %{error: "Description is required"})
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
