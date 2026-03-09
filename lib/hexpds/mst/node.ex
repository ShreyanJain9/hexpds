defmodule Hexpds.MST.Node do
  @moduledoc """
  Type  definitions for both internal MST nodes and leaf nodes
  """

  alias Hexpds.CID

  # `:internal` or `:leaf`
  defstruct type: :internal,
            # Only for leaf nodes
            key: nil,
            # CID only for leaf nodes
            value: nil,
            # CID for internal nodes
            pointer: nil

  @type t :: %__MODULE__{
          type: :internal | :leaf,
          key: String.t() | nil,
          value: CID.t() | nil,
          pointer: CID.t() | nil
        }
end
