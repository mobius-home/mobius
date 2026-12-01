defmodule Mobius.EventLog.PersistenceTest do
  use ExUnit.Case, async: true

  alias Mobius.Event
  alias Mobius.EventLog.Persistence

  defp events() do
    [
      Event.new("test", "a.b.c", %{a: 1}, %{}, timestamp: 1),
      Event.new("test", "d.e.f", %{a: 2}, %{}, timestamp: 2)
    ]
  end

  test "encode round-trips through decode" do
    events = events()
    bin = Persistence.encode(events)

    assert <<0x01, _payload::binary>> = bin
    assert {:ok, ^events} = Persistence.decode(bin)
  end

  test "encode honors the compression level" do
    events = for i <- 1..50, do: Event.new("test", "a.b.c", %{a: 1}, %{}, timestamp: i)

    compressed = Persistence.encode(events, compression_level: 9)
    uncompressed = Persistence.encode(events, compression_level: 0)

    assert byte_size(compressed) < byte_size(uncompressed)
    assert {:ok, ^events} = Persistence.decode(compressed)
    assert {:ok, ^events} = Persistence.decode(uncompressed)
  end

  test "decode accepts uncompressed version 1 payloads" do
    events = events()
    bin = <<0x01, :erlang.term_to_binary(events)::binary>>

    assert {:ok, ^events} = Persistence.decode(bin)
  end

  test "decode returns an error tuple for a corrupt payload" do
    assert {:error, :corrupt_event_log} = Persistence.decode(<<0x01, 255, 254, 253, 252>>)
  end

  test "decode rejects a payload that is not a list of events" do
    assert {:error, :corrupt_event_log} =
             Persistence.decode(<<0x01, :erlang.term_to_binary(:boom)::binary>>)
  end

  test "decode rejects an unknown format version" do
    assert {:error, :invalid_binary_format} = Persistence.decode(<<0x02, 1, 2, 3>>)
    assert {:error, :invalid_binary_format} = Persistence.decode(<<>>)
  end

  @tag capture_log: true
  test "decode drops entries that are not the current Event struct" do
    [event | _] = events()
    bin = <<0x01, :erlang.term_to_binary([event, %{not: :an_event}, :junk])::binary>>

    assert {:ok, [^event]} = Persistence.decode(bin)
  end
end
