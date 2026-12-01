defmodule Mobius.JSONExport do
  @moduledoc false

  # Builds the JSON export documents. JSON is write-only here on purpose:
  # whoever receives an export reads it with an ordinary JSON parser, so
  # nothing downstream has to decode Erlang terms from another machine.

  alias Mobius.Event

  @format_version 1

  @doc """
  Encode a list of metrics as a JSON document
  """
  @spec metrics([Mobius.metric()]) :: iodata()
  def metrics(metrics) do
    encode(%{version: @format_version, metrics: metrics})
  end

  @doc """
  Encode a list of events as a JSON document
  """
  @spec events([Event.t()]) :: iodata()
  def events(events) do
    encode(%{version: @format_version, events: Enum.map(events, &Map.from_struct/1)})
  end

  defp encode(document) do
    document
    |> normalize()
    |> JSON.encode_to_iodata!()
  end

  @doc """
  Turn any term into one that always encodes as JSON

  Tags and measurements can hold arbitrary terms, so an export must not fail
  on the first tuple or pid. Atoms become strings and anything JSON has no
  representation for becomes its `inspect/1` text.
  """
  @spec normalize(term()) :: term()
  def normalize(value) when is_number(value) or is_boolean(value) or is_nil(value), do: value
  def normalize(value) when is_atom(value), do: Atom.to_string(value)

  def normalize(value) when is_binary(value) do
    if String.valid?(value), do: value, else: inspect(value)
  end

  def normalize(value) when is_list(value) do
    if List.improper?(value), do: inspect(value), else: Enum.map(value, &normalize/1)
  end

  def normalize(value) when is_struct(value) do
    if String.Chars.impl_for(value), do: to_string(value), else: inspect(value)
  end

  def normalize(value) when is_map(value) do
    Map.new(value, fn {key, val} -> {normalize_key(key), normalize(val)} end)
  end

  def normalize(value), do: inspect(value)

  defp normalize_key(key) when is_atom(key), do: Atom.to_string(key)

  defp normalize_key(key) when is_binary(key) do
    if String.valid?(key), do: key, else: inspect(key)
  end

  defp normalize_key(key), do: inspect(key)
end
