Mix.install([:httpoison, :jason])

defmodule LoadTest do
  @base_url "http://localhost:4000"
  
  def run_test(num_requests, concurrency, test_name) do
    IO.puts "\n=== 🚀 #{test_name} ==="
    IO.puts "Requests: #{num_requests}, Concorrência: #{concurrency}"
    
    tasks = 
      for i <- 1..num_requests do
        Task.async(fn ->
          # Gera user_ids distribuídos entre 0-9999 para testar sharding
          user_id = :rand.uniform(10_000) - 1
          task_desc = "Task #{i} - Load test"
          
          start_time = System.monotonic_time(:microsecond)
          
          result = 
            case HTTPoison.post(
              "#{@base_url}/tasks/#{user_id}",
              Jason.encode!(%{description: task_desc}),
              [{"Content-Type", "application/json"}],
              timeout: 5000, recv_timeout: 5000
            ) do
              {:ok, %{status_code: 201}} -> :success
              {:ok, %{status_code: code}} -> {:error, "Status #{code}"}
              error -> {:error, inspect(error)}
            end
          
          end_time = System.monotonic_time(:microsecond)
          duration = end_time - start_time
          
          {result, duration, user_id}
        end)
      end
    
    results = Task.await_many(tasks, :infinity)
    
    successes = Enum.count(results, &(elem(&1, 0) == :success))
    errors = Enum.count(results, &(elem(&1, 0) != :success))
    durations = Enum.map(results, &elem(&1, 1))
    
    total_time = Enum.sum(durations) / 1_000_000  # converter para segundos
    avg_duration = Enum.sum(durations) / length(durations) / 1000  # ms
    max_duration = Enum.max(durations) / 1000  # ms
    min_duration = Enum.min(durations) / 1000  # ms
    req_per_sec = successes / total_time
    
    IO.puts "📊 Resultados:"
    IO.puts "  ✅ Sucessos: #{successes}"
    IO.puts "  ❌ Erros: #{errors}"
    IO.puts "  📈 Requests/segundo: #{Float.round(req_per_sec, 2)}"
    IO.puts "  ⏱️  Duração média: #{Float.round(avg_duration, 2)} ms"
    IO.puts "  🚀 Duração mínima: #{Float.round(min_duration, 2)} ms"
    IO.puts "  🐢 Duração máxima: #{Float.round(max_duration, 2)} ms"
    
    # Verificar stats dos shards
    {:ok, counter_resp} = HTTPoison.get("#{@base_url}/counter")
    total_tasks = Jason.decode!(counter_resp.body)["value"]
    IO.puts "  🔢 Total de tarefas no sistema: #{total_tasks}"
    
    # Verificar distribuição entre shards
    check_shard_distribution()
    
    %{
      requests_per_second: req_per_sec,
      avg_duration_ms: avg_duration,
      success_rate: successes / num_requests
    }
  end
  
  defp check_shard_distribution do
    {:ok, resp} = HTTPoison.get("#{@base_url}/debug/sharding")
    shards = Jason.decode!(resp.body)["shards"]
    
    active_shards = Enum.count(shards, & &1["alive"])
    IO.puts "  🎯 Shards ativos: #{active_shards}/100"
  end
  
  def measure_memory_usage do
    memory = :erlang.memory()
    total = memory[:total] / 1024 / 1024
    processes = memory[:processes_used] / 1024 / 1024
    
    IO.puts "\n💾 Uso de Memória:"
    IO.puts "  Total: #{Float.round(total, 2)} MB"
    IO.puts "  Processos: #{Float.round(processes, 2)} MB"
    IO.puts "  Processos ativos: #{length(Process.list())}"
  end
end

# Executar testes em diferentes níveis de carga
IO.puts "=" |> String.duplicate(50)
IO.puts "🎯 TESTE DE CARGA - COUNTER APP COM SHARDING"
IO.puts "=" |> String.duplicate(50)

# Teste 1: Carga leve
results1 = LoadTest.run_test(100, 10, "CARGA LEVE")

# Teste 2: Carga média  
:timer.sleep(2000)  # Descanso entre testes
results2 = LoadTest.run_test(500, 50, "CARGA MÉDIA")

# Teste 3: Carga pesada
:timer.sleep(2000)
results3 = LoadTest.run_test(1000, 100, "CARGA PESADA")

LoadTest.measure_memory_usage()

# Resumo comparativo
IO.puts "\n" <> "=" |> String.duplicate(50)
IO.puts "📈 RESUMO COMPARATIVO"
IO.puts "=" |> String.duplicate(50)
IO.puts "Carga Leve:   #{Float.round(results1.requests_per_second, 2)} req/s"
IO.puts "Carga Média:  #{Float.round(results2.requests_per_second, 2)} req/s"  
IO.puts "Carga Pesada: #{Float.round(results3.requests_per_second, 2)} req/s"
IO.puts "=" |> String.duplicate(50)
