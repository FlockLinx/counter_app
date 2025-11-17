defmodule CounterApp.TaskManager do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def add_task(user, task_description) do
    GenServer.call(__MODULE__, {:add_task, user, task_description})
  end

  def complete_task(user, task_id) do
    GenServer.call(__MODULE__, {:complete_task, user, task_id})
  end

  def get_user_tasks(user) do
    GenServer.call(__MODULE__, {:get_user_tasks, user})
  end

  def list_all_users do
    GenServer.call(__MODULE__, :list_all_users)
  end

  def delete_user(user) do
    GenServer.call(__MODULE__, {:delete_user, user})
  end

  @impl true
  def init(_) do
    {:ok, %{users: %{}}}
  end

  @impl true
  def handle_call({:add_task, user_id, description}, _from, %{users: users} = state) do
    task_id = System.unique_integer([:positive])

    task = %{
      id: task_id,
      description: description,
      completed: false,
      created_at: DateTime.utc_now()
    }

    user_tasks = Map.get(users, user_id, [])
    updated_user_tasks = [task | user_tasks]
    updated_users = Map.put(users, user_id, updated_user_tasks)

    CounterApp.Counter.increment_user(user_id)

    {:reply, {:ok, task_id}, %{state | users: updated_users}}
  end

  def handle_call({:complete_task, user_id, task_id}, _from, %{users: users} = state) do
    case Map.get(users, user_id, []) do
      [] ->
        {:reply, {:error, :user_not_found}, state}

      user_tasks ->
        task = Enum.find(user_tasks, &(&1.id == task_id))

        case task do
          nil ->
            {:reply, {:error, :task_not_found}, state}

          %{completed: true} ->
            {:reply, {:error, :task_already_completed}, state}

          task ->
            updated_tasks =
              Enum.map(user_tasks, fn t ->
                if t.id == task_id, do: %{t | completed: true}, else: t
              end)

            updated_users = Map.put(users, user_id, updated_tasks)
            {:reply, {:ok, :task_completed}, %{state | users: updated_users}}
        end
    end
  end

  @impl true
  def handle_call({:get_user_tasks, user_id}, _from, %{users: users} = state) do
    user_tasks = Map.get(users, user_id, [])

    stats = %{
      total: length(user_tasks),
      pending: Enum.count(user_tasks, &(!&1.completed)),
      completed: Enum.count(user_tasks, & &1.completed)
    }

    {:reply, {:ok, user_tasks, stats}, state}
  end

  @impl true
  def handle_call(:list_all_users, _from, %{users: users} = state) do
    user_stats =
      Enum.map(users, fn {user_id, tasks} ->
        %{
          user_id: user_id,
          total_tasks: length(tasks),
          pending_tasks: Enum.count(tasks, &(!&1.completed)),
          completed_tasks: Enum.count(tasks, & &1.completed)
        }
      end)

    {:reply, user_stats, state}
  end

  @impl true
  def handle_call({:delete_user, user_id}, _from, %{users: users} = state) do
    user_task_count = length(Map.get(users, user_id, []))

    if user_task_count > 0 do
      IO.puts("Usuário #{user_id} deletado com #{user_task_count} tarefas")
    end

    updated_users = Map.delete(users, user_id)
    {:reply, {:ok, :user_deleted}, %{state | users: updated_users}}
  end
end
