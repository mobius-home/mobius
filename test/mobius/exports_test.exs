defmodule Mobius.ExportsTest do
  use ExUnit.Case, async: true

  alias Mobius.Exports

  @tag :tmp_dir
  test "export all metrics as JSON", %{tmp_dir: tmp_dir} do
    metrics = [
      Telemetry.Metrics.last_value("make.json.value", tags: [:kind]),
      Telemetry.Metrics.last_value("make.another.value"),
      Telemetry.Metrics.summary("make.summary.value")
    ]

    args =
      tmp_dir
      |> make_args()
      |> Keyword.merge(metrics: metrics, mobius_instance: :export_json)

    {:ok, _} = start_supervised({Mobius, args})
    :telemetry.execute([:make, :json], %{value: 100}, %{kind: :wired})
    :telemetry.execute([:make, :another], %{value: 1.5}, %{})
    :telemetry.execute([:make, :summary], %{value: 10}, %{})

    # make sure there's time for the scraper
    Process.sleep(2_200)

    json = Exports.json(mobius_instance: :export_json)

    assert %{"version" => 1, "metrics" => [_ | _] = exported} = JSON.decode!(json)

    assert Enum.all?(exported, &is_integer(&1["timestamp"]))

    assert %{"type" => "last_value", "value" => 100, "tags" => %{"kind" => "wired"}} =
             Enum.find(exported, &(&1["name"] == "make.json.value"))

    # float values survive, which the format this replaced could not parse
    assert %{"value" => 1.5, "tags" => %{}} =
             Enum.find(exported, &(&1["name"] == "make.another.value"))

    refute Enum.any?(exported, &(&1["type"] == "summary"))

    # a window that ends before any scrape exports nothing
    assert %{"metrics" => []} =
             JSON.decode!(Exports.json(mobius_instance: :export_json, from: 0, to: 1))
  end

  @tag :tmp_dir
  test "export JSON to a file", %{tmp_dir: tmp_dir} do
    {:ok, _} = start_supervised({Mobius, make_args(tmp_dir)})

    {:ok, file} = Exports.json(out_dir: tmp_dir)

    assert Path.dirname(file) == tmp_dir
    assert Path.basename(file) =~ ~r/^\d{14}-metrics\.json$/
    assert JSON.decode!(File.read!(file)) == %{"version" => 1, "metrics" => []}
  end

  @tag :tmp_dir
  test "export JSON to a directory that does not exist", %{tmp_dir: tmp_dir} do
    {:ok, _} = start_supervised({Mobius, make_args(tmp_dir)})

    assert {:error, %Mobius.FileError{error: :enoent, operation: "write"}} =
             Exports.json(out_dir: Path.join(tmp_dir, "missing"))
  end

  defp make_args(persistence_dir) do
    [
      metrics: [],
      persistence_dir: persistence_dir
    ]
  end
end
