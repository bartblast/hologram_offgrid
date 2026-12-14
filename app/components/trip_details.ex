defmodule Offgrid.Components.TripDetails do
  @moduledoc """
  The trip's own card: its name and dates, and the button that deletes it. Every keystroke is
  a write to the client's database, so the panel header behind the card renames itself at once.
  Deleting removes everything on the trip too, through `Offgrid.Trips.delete_trip/1`.
  """

  use Hologram.Component
  use Hologram.DB

  alias Hologram.Auth
  alias Offgrid.Entities.Trip
  alias Offgrid.Pages.TripsPage
  alias Offgrid.Queries
  alias Offgrid.Trips
  alias Offgrid.Utils.DateFormat

  derived :trip, Trip, fn trip_id -> trip_query(trip_id) end
  prop :trip_id, :string
  prop :user_id, :string

  # Mounts in a page that is already loaded, and a component initialized on the client needs
  # init/2 even when it has nothing to set up.
  def init(_props, component), do: component

  def template do
    ~HOLO"""
    {%if @trip}
      <div class="scrim" $click={action: :close_details, target: "page"}></div>

      <div class="card wide">
        <h2>{@trip.name}</h2>
        <p class="sub">Trip details</p>

        <label>Name</label>
        <input class="inp" id="details_name" value={@trip.name} $change={:edit, field: :name} />

        <div class="pair">
          <div>
            <label>Starts</label>
            <input
              class="inp"
              id="details_starts_on"
              type="date"
              value={DateFormat.to_input(@trip.starts_on)}
              $change={:edit_date, field: :starts_on}
            />
          </div>

          <div>
            <label>Ends</label>
            <input
              class="inp"
              id="details_ends_on"
              type="date"
              value={DateFormat.to_input(@trip.ends_on)}
              $change={:edit_date, field: :ends_on}
            />
          </div>
        </div>

        {%if deletable?(@user_id, @trip_id)}
          <div class="ed-foot">
            <button class="danger" type="button" $click="delete">Delete trip</button>
          </div>
        {/if}
      </div>
    {/if}
    """
  end

  def action(:delete, _params, component) do
    Trips.delete_trip(component.props.trip_id)

    put_page(component, TripsPage)
  end

  def action(:edit, params, component) do
    DB.update!(Trip, component.props.trip_id, %{params.field => params.event.value})

    component
  end

  # The date input emits half-typed dates on the way to a complete one. Writing them would empty
  # the field under the person typing.
  def action(:edit_date, params, component) do
    write_date(component, params.field, DateFormat.parse(params.event.value))
  end

  # Organizers only. The server checks again when the batch lands.
  defp deletable?(user_id, trip_id) do
    Auth.can?(user_id, :delete, %Trip{id: trip_id})
  end

  defp trip_query(trip_id), do: Queries.trip(trip_id)

  defp write_date(component, _field, nil), do: component

  # A date moved past the other one takes it along, so a trip never runs backwards and nobody
  # has to edit the other field first.
  defp write_date(component, field, date) do
    DB.update!(Trip, component.props.trip_id, date_changes(component.derived.trip, field, date))

    component
  end

  defp date_changes(trip, :starts_on, date) do
    if Date.compare(date, trip.ends_on) == :gt do
      %{ends_on: date, starts_on: date}
    else
      %{starts_on: date}
    end
  end

  defp date_changes(trip, :ends_on, date) do
    if Date.compare(date, trip.starts_on) == :lt do
      %{ends_on: date, starts_on: date}
    else
      %{ends_on: date}
    end
  end
end
