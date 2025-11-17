defmodule CounterApp.Counter do
  use GenServer

  # API pública melhorada
  def start_link(initial_value \\ 0) do
    GenServer.start_link(__MODULE__, initial_value, name: __MODULE__)
  end

  def current, do: GenServer.call(__MODULE__, :current)
  # Mudamos para call para confirmar
  def increment, do: GenServer.call(__MODULE__, :increment)
  def decrement, do: GenServer.call(__MODULE__, :decrement)
  def reset, do: GenServer.call(__MODULE__, :reset)
  def add(value), do: GenServer.call(__MODULE__, {:add, value})
  def stats, do: GenServer.call(__MODULE__, :stats)

  # Nova funcionalidade: histórico de operações
  def history, do: GenServer.call(__MODULE__, :history)

  # Callbacks do GenServer
  @impl true
  def init(initial_value) do
    {:ok,
     %{
       value: initial_value,
       history: [],
       total_operations: 0
     }}
  end

  @impl true
  def handle_call(:current, _from, %{value: value} = state) do
    {:reply, value, state}
  end

  @impl true
  def handle_call(
        :increment,
        _from,
        %{value: value, history: history, total_operations: ops} = state
      ) do
    new_value = value + 1
    # Mantém só 10 últimas
    new_history = [{:increment, DateTime.utc_now()} | Enum.take(history, 9)]
    new_state = %{state | value: new_value, history: new_history, total_operations: ops + 1}
    {:reply, new_value, new_state}
  end

  @impl true
  def handle_call(
        :decrement,
        _from,
        %{value: value, history: history, total_operations: ops} = state
      ) do
    new_value = value - 1
    new_history = [{:decrement, DateTime.utc_now()} | Enum.take(history, 9)]
    new_state = %{state | value: new_value, history: new_history, total_operations: ops + 1}
    {:reply, new_value, new_state}
  end

  @impl true
  def handle_call(
        {:add, amount},
        _from,
        %{value: value, history: history, total_operations: ops} = state
      ) do
    new_value = value + amount
    new_history = [{{:add, amount}, DateTime.utc_now()} | Enum.take(history, 9)]
    new_state = %{state | value: new_value, history: new_history, total_operations: ops + 1}
    {:reply, new_value, new_state}
  end

  @impl true
  def handle_call(:reset, _from, %{history: history, total_operations: ops} = state) do
    new_history = [{:reset, DateTime.utc_now()} | Enum.take(history, 9)]
    new_state = %{state | value: 0, history: new_history, total_operations: ops + 1}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stats, _from, %{value: value, total_operations: ops, history: history} = state) do
    stats = %{
      current_value: value,
      total_operations: ops,
      recent_operations: history,
      is_positive: value > 0,
      is_even: rem(value, 2) == 0,
      last_updated: List.first(history)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:history, _from, %{history: history} = state) do
    {:reply, history, state}
  end
end
