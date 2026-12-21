defmodule Offgrid.Components.TripList do
  @moduledoc """
  Every trip the person is on, newest first, because the trip you just made is usually the one
  you want.

  The query asks for all trips and gets back only those the session's memberships let it read,
  so nothing here filters by user.
  """

  use Hologram.Component
  use Hologram.DB

  alias Hologram.UI.Link
  alias Offgrid.Components.BasemapThumb
  alias Offgrid.Entities.Trip
  alias Offgrid.Pages.TripPage
  alias Offgrid.Utils.DateFormat

  derived :trips, [Trip], &trips_query/0

  def template do
    ~HOLO"""
    {%if @trips == []}
      <div class="blank">
        <b>No trips yet</b>
        <span>Start one and it shows up here, on every device you use.</span>
      </div>
    {/if}

    <div class="rowlist">
      {%for trip <- @trips}
        <Link class="triprow" to={TripPage, id: trip.id}>
          <BasemapThumb slug={trip.basemap.slug} />

          <div>
            <b>{trip.name}</b>
            <span>{DateFormat.span(trip.starts_on, trip.ends_on)}</span>
          </div>
        </Link>
      {/for}
    </div>
    """
  end

  # A trip whose basemap is not in the browser yet is left out, since each row draws its map.
  defp trips_query do
    Trip
    |> filter(basemap.id != nil)
    |> include(basemap)
    |> sort(created_at: :desc)
  end
end
