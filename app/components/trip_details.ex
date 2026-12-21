defmodule Offgrid.Components.TripDetails do
  @moduledoc """
  The trip's own card: its name and dates, and the button that deletes it. The name is saved to
  the client's database when you pause typing and when you leave the field, so the panel header
  behind the card renames itself without a save button. An empty name is not saved: the field
  says so, and leaving it brings the saved name back. Deleting removes everything on the trip
  too, through `Offgrid.Trips.delete_trip/1`.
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

  # The name as you type it, as %{error:, saved:, value:}, held until the field loses focus. The
  # input shows it rather than the saved row, since a render between two saves would otherwise
  # put the saved name back under your cursor.
  state :typed, :map, default: nil

  def template do
    ~HOLO"""
    {%if @trip}
      <div class="scrim" $click={action: :close_details, target: "page"}></div>

      <div class="card wide">
        <h2>{@trip.name}</h2>
        <p class="sub">Trip details</p>

        <label>Name</label>
        <input
          class="inp"
          id="details_name"
          value={shown_name(@typed, @trip)}
          aria-invalid={if error(@typed) do "true" end}
          aria-describedby={if error(@typed) do "details_name_error" end}
          $change="type_name"
          $change.debounce(400)="save_name"
          $blur="leave_name"
          $key_down.escape="leave_name"
        />
        {%if error(@typed)}
          <p class="err" id="details_name_error" role="alert">{error(@typed)}</p>
        {/if}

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

        {%if deletable?(@user_id, @trip)}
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

  # The date input emits half-typed dates on the way to a complete one. Writing them would empty
  # the field under the person typing.
  def action(:edit_date, params, component) do
    write_date(component, params.field, DateFormat.parse(params.event.value))
  end

  # Leaving the field saves what is left and lets the input show the row again, so an empty name
  # gives way to the saved one. Escape closes the card without taking focus out of the field,
  # so it leaves the field too. The save still waiting for a pause then finds nothing to do.
  def action(:leave_name, _params, component) do
    component
    |> save_name()
    |> put_state(:typed, nil)
  end

  # A pause in the typing.
  def action(:save_name, _params, component) do
    save_name(component)
  end

  # A keystroke only shows. The message stays until the next save, so it doesn't flicker while
  # you retype.
  def action(:type_name, params, component) do
    put_state(component, :typed, %{
      error: error(component.state.typed),
      saved: false,
      value: params.event.value
    })
  end

  # Organizers only. The server checks again when the batch lands.
  defp deletable?(user_id, trip) do
    Auth.can?(user_id, :delete, trip)
  end

  defp error(%{error: error}), do: error

  defp error(nil), do: nil

  # Writes only what was typed since the last save, so leaving the field after one writes
  # nothing, and doesn't undo what somebody else wrote since. A refused name says what it needs.
  # Anything else the person can't fix by typing.
  defp save_name(component) do
    case component.state.typed do
      %{saved: false, value: name} = typed ->
        case DB.update(Trip, component.props.trip_id, name: name) do
          {:ok, _trip} ->
            put_state(component, :typed, %{typed | error: nil, saved: true})

          {:error, %{name: _reasons}} ->
            put_state(component, [:typed, :error], "Give the trip a name.")

          {:error, _reason} ->
            put_state(component, [:typed, :error], "This change couldn't be saved.")
        end

      _typed ->
        component
    end
  end

  defp shown_name(%{value: value}, _trip), do: value

  defp shown_name(nil, trip), do: trip.name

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
