defmodule Mobius.JSONExportTest do
  use ExUnit.Case, async: true

  alias Mobius.{Event, JSONExport}

  defp decode(iodata), do: iodata |> IO.iodata_to_binary() |> JSON.decode!()

  test "metrics document" do
    metrics = [
      %{name: "a.b", type: :last_value, value: 1.5, tags: %{host: "a"}, timestamp: 123},
      %{name: "c.d", type: :counter, value: 2, tags: %{}, timestamp: 124}
    ]

    assert decode(JSONExport.metrics(metrics)) == %{
             "version" => 1,
             "metrics" => [
               %{
                 "name" => "a.b",
                 "type" => "last_value",
                 "value" => 1.5,
                 "tags" => %{"host" => "a"},
                 "timestamp" => 123
               },
               %{
                 "name" => "c.d",
                 "type" => "counter",
                 "value" => 2,
                 "tags" => %{},
                 "timestamp" => 124
               }
             ]
           }
  end

  test "empty documents" do
    assert decode(JSONExport.metrics([])) == %{"version" => 1, "metrics" => []}
    assert decode(JSONExport.events([])) == %{"version" => 1, "events" => []}
  end

  test "events document" do
    event = Event.new("session", "a.b.c", %{a: 1}, %{b: :c}, timestamp: 5, group: :net)

    assert decode(JSONExport.events([event])) == %{
             "version" => 1,
             "events" => [
               %{
                 "name" => "a.b.c",
                 "group" => "net",
                 "timestamp" => 5,
                 "session" => "session",
                 "measurements" => %{"a" => 1},
                 "tags" => %{"b" => "c"}
               }
             ]
           }
  end

  test "terms JSON cannot represent never fail the export" do
    pid = self()
    ref = make_ref()

    tags = %{
      :tuple => {:a, 1},
      :pid => pid,
      :ref => ref,
      :fun => &is_atom/1,
      :invalid_utf8 => <<255, 254>>,
      :improper => [1 | 2],
      :nested => [%{deep: {1, 2}}, nil, true, :atom],
      :struct => %Event{name: "x"},
      :datetime => ~U[2026-12-01 08:00:00Z],
      {:tuple, :key} => 1,
      2 => "integer key",
      <<255>> => "invalid key"
    }

    metric = %{name: "a.b", type: :sum, value: 1, tags: tags, timestamp: 1}

    assert %{"metrics" => [%{"tags" => decoded}]} = decode(JSONExport.metrics([metric]))

    assert decoded["tuple"] == "{:a, 1}"
    assert decoded["pid"] == inspect(pid)
    assert decoded["ref"] == inspect(ref)
    assert decoded["fun"] == "&:erlang.is_atom/1"
    assert decoded["invalid_utf8"] == "<<255, 254>>"
    assert decoded["improper"] == "[1 | 2]"
    assert decoded["nested"] == [%{"deep" => "{1, 2}"}, nil, true, "atom"]
    assert decoded["struct"] == inspect(%Event{name: "x"})
    assert decoded["datetime"] == "2026-12-01 08:00:00Z"
    assert decoded["{:tuple, :key}"] == 1
    assert decoded["2"] == "integer key"
    assert decoded["<<255>>"] == "invalid key"
  end
end
