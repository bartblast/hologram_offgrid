defmodule Offgrid.Components.Faces do
  @moduledoc """
  Who is here, as a row of faces: everyone else the page knows is present, then you.

  The page keeps who is present in its state, from broadcasts. This component adds each face's
  `Offgrid.MemberColor`, which needs the trip's member list, read through a derived field.
  """

  use Hologram.Component

  alias Hologram.Auth.RoleGrant
  alias Offgrid.MemberColor
  alias Offgrid.Queries

  derived :grants, [RoleGrant], fn trip_id -> members_query(trip_id) end
  prop :present, :list
  prop :trip_id, :string
  prop :user_id, :string
  prop :you, :string

  def template do
    ~HOLO"""
    {%for face <- faces(@present, @grants, @user_id)}
      <div class={"face " <> face.color}>{face.initials}</div>
    {/for}

    <div class="face y">{@you}</div>
    """
  end

  defp faces(present, grants, user_id) do
    Enum.map(present, &Map.put(&1, :color, MemberColor.of(grants, user_id, &1.id)))
  end

  defp members_query(trip_id), do: Queries.members(trip_id)
end
