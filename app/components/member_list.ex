defmodule Offgrid.Components.MemberList do
  @moduledoc """
  Who is on this trip, read from the role grants themselves - there is no members table. The
  query is filtered by `allow :read_roles` on Trip, and one person can hold several grants, so
  rows collapse to one per person here.

  The browser decides from the grants it holds whether to show the add and remove controls,
  and the server checks the same rules when the write lands. Adding and removing are plain
  actions, and the email lookup is local, so both work offline.
  """

  use Hologram.Component
  use Hologram.DB

  alias Hologram.Auth
  alias Hologram.Auth.RoleGrant
  alias Offgrid.Components.MemberInput
  alias Offgrid.Entities.Trip
  alias Offgrid.MemberColor
  alias Offgrid.Queries

  derived :grants, [RoleGrant], fn trip_id -> members_query(trip_id) end
  derived :trip, Trip, fn trip_id -> Queries.trip(trip_id) end
  prop :present, :list, default: []
  prop :trip_id, :string
  prop :user_id, :string

  def template do
    ~HOLO"""
    {%for row <- rows(@grants, @present, @user_id, @trip)}
      <div class="mrow">
        <i class={row.color}></i>{row.grant.user.name} <em>{role_label(row.grant.role)}</em>

        {%if row.removable}
          <button
            class="remove"
            type="button"
            aria-label="Remove"
            $click={:remove, user_id: row.grant.user_id}
          >
            <svg viewBox="0 0 12 12" aria-hidden="true">
              <path d="M3.2 3.2 L8.8 8.8 M8.8 3.2 L3.2 8.8" />
            </svg>
          </button>
        {/if}
      </div>
    {/for}

    {%if @trip}
      {%if Auth.can?(@user_id, :grant_role, @trip)}
        <MemberInput cid="member_input" on_add={:add} target={@cid} />
      {/if}
    {/if}
    """
  end

  # Granting a role somebody already holds keeps the grant they have, so adding twice is not an
  # error.
  def action(:add, params, component) do
    Auth.grant_role(params.user, :member, component.derived.trip)

    component
  end

  # Revokes every role the person holds on the trip, not just the one the row shows.
  def action(:remove, params, component) do
    trip = component.derived.trip

    component.derived.grants
    |> Enum.filter(&(&1.user_id == params.user_id))
    |> Enum.each(&Auth.revoke_role(params.user_id, &1.role, trip))

    component
  end

  defp members_query(trip_id) do
    trip_id
    |> Queries.members()
    |> include(user)
  end

  defp role_label(:member), do: "Member"

  defp role_label(:organizer), do: "Organizer"

  # One row per person, in join order, with the strongest role they hold: organizer, which
  # extends member - this only works because Offgrid's roles form a chain. You and anyone
  # present right now carry your colour, and everyone else the hollow dot. Only somebody else's
  # row can be removed, and only by someone who may revoke roles. A person whose account is not in
  # the browser yet gets no row, since each one shows a name, but still counts for the colours.
  defp rows(grants, present, user_id, trip) do
    may_remove = may_revoke?(user_id, trip)

    strongest =
      Enum.reduce(grants, %{}, fn grant, acc ->
        Map.update(acc, grant.user_id, grant, &stronger(&1, grant))
      end)

    for %{user: user, user_id: id} <- Enum.uniq_by(grants, & &1.user_id), user != nil do
      here = id == user_id or Enum.any?(present, &(&1.id == id))

      color =
        if here do
          MemberColor.of(grants, user_id, id)
        else
          "off"
        end

      %{
        color: color,
        grant: Map.fetch!(strongest, id),
        removable: may_remove and id != user_id
      }
    end
  end

  # Until the trip is in the browser's database, nobody may remove anyone.
  defp may_revoke?(_user_id, nil), do: false

  defp may_revoke?(user_id, trip), do: Auth.can?(user_id, :revoke_role, trip)

  defp stronger(%{role: :organizer} = held, _grant), do: held

  defp stronger(_held, %{role: :organizer} = grant), do: grant

  defp stronger(held, _grant), do: held
end
