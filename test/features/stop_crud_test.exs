defmodule Offgrid.Features.StopCrudTest do
  use Offgrid.FeatureCase, async: false

  alias Hologram.DB
  alias Offgrid.Entities.Stop
  alias Offgrid.Pages.TripPage

  setup do
    [trip: create_trip()]
  end

  feature "adds a stop, renames it, moves it to another day, times it and deletes it", %{
    session: session,
    trip: trip
  } do
    create_stop(trip, date: ~D[2026-03-28], name: "Haneda arrival", time: ~T[09:00:00])

    session
    |> sign_in(trip)
    |> assert_text(css(".lpanel"), "Haneda arrival")
    |> assert_has(css(".day", count: 1))
    |> refute_has(css(".pin"))
    # + arms the map rather than creating anything. Pointing at the map is what creates.
    |> click(css(".addb"))
    |> assert_has(css(".addb.on"))
    |> click(css("#canvas"))
    # The new stop lands on the first day of the trip, opens its own editor, and is pinned
    # where the click fell - all from one local write, before anything travels.
    |> assert_text(css(".ed-title"), "New stop")
    |> assert_text(css(".ed-sub"), "Sat 28 Mar")
    |> assert_has(css(".pin.mine", count: 1))
    |> refute_has(css(".addb.on"))
    |> erase(css("#stop_name"))
    |> send_keys(css("#stop_name"), ["Tsukiji breakfast"])
    # The title and the list both show the name as it's typed, before it's saved.
    |> assert_text(css(".ed-title"), "Tsukiji breakfast")
    |> assert_text(css(".stop.open"), "Tsukiji breakfast")
    # Picking a day moves the stop in the itinerary. A second day heading appearing is the
    # list re-deriving its own grouping.
    |> click(css(".cal button", text: "30"))
    |> assert_text(css(".ed-sub"), "Mon 30 Mar")
    |> assert_text(css(".lpanel"), "Mon 30 Mar")
    |> assert_has(css(".day", count: 2))
    |> click(css(".times button", text: "14:30"))
    |> assert_text(css(".stop.open"), "14:30")
    |> click(button("Delete stop"))
    # Deleting closes the editor and collapses the day it was the only stop of.
    |> refute_has(css(".editor"))
    |> assert_has(css(".day", count: 1))
    |> refute_has(css(".lpanel", text: "Tsukiji breakfast"))
    |> assert_text(css(".lpanel"), "Haneda arrival")
  end

  feature "shows a stop's description on its itinerary row", %{session: session, trip: trip} do
    create_stop(trip, date: ~D[2026-03-28], name: "Haneda arrival", time: ~T[09:00:00])

    session
    |> sign_in(trip)
    |> click(css(".stop", text: "Haneda arrival"))
    |> assert_text(css(".stop.open .stop-summary"), "09:00")
    |> fill_in(css("#stop_description"), with: "Train to Shinagawa")
    # The summary follows the typing. Leaving the field is what saves it.
    |> assert_text(css(".stop.open .stop-summary"), "09:00 · Train to Shinagawa")
    |> send_keys([:tab])
    |> await_pending_writes(0)
    # Read back from the server, so the description was a row and not only a screen.
    |> visit(TripPage, id: trip.id)
    |> assert_text(css(".stop .stop-summary"), "09:00 · Train to Shinagawa")
  end

  feature "keeps a stop's name while it is blank, and removes a cleared description", %{
    session: session,
    trip: trip
  } do
    create_stop(trip,
      date: ~D[2026-03-28],
      description: "Train to Shinagawa",
      name: "Haneda arrival",
      time: ~T[09:00:00]
    )

    session
    |> sign_in(trip)
    |> click(css(".stop", text: "Haneda arrival"))
    |> erase(css("#stop_name"))
    # A stop needs a name, so the empty one isn't saved: the field says why, and the title reads
    # the saved name.
    |> assert_text(css("#stop_name_error"), "Give the stop a name.")
    |> assert_has(css("#stop_name[aria-invalid=true][aria-describedby=stop_name_error]"))
    |> assert_text(css(".ed-title"), "Haneda arrival")
    |> send_keys(css("#stop_name"), ["Shinagawa"])
    |> assert_text(css(".ed-title"), "Shinagawa")
    |> refute_has(css("#stop_name_error"))
    |> refute_has(css("#stop_name[aria-invalid]"))
    |> erase(css("#stop_description"))
    |> refute_has(css(".stop.open .stop-summary", text: "Train to Shinagawa"))
    # Leaving the field saves it, so the write is there to wait for.
    |> send_keys([:tab])
    |> await_pending_writes(0)

    # Read back from the server: the description is gone rather than an empty string.
    assert [%Stop{description: nil, name: "Shinagawa"}] = DB.read(Stop)
  end

  @sessions 2
  feature "closes the editor when somebody else deletes the stop",
          %{sessions: [nora, tom], trip: trip} do
    create_stop(trip, date: ~D[2026-03-29], name: "Ryokan")

    nora = sign_in(nora, trip)
    tom = sign_in(tom, trip, name: "Tom Reyes", email: "tom@offgrid.test")

    nora
    |> click(css(".stop", text: "Ryokan"))
    |> assert_text(css(".ed-title"), "Ryokan")

    tom
    |> click(css(".stop", text: "Ryokan"))
    |> click(button("Delete stop"))
    |> refute_has(css(".editor"))

    # The row went out from under Nora's open editor. The editor closes rather than dying on a
    # stop that is no longer there - which is the overlay a crash would have put on screen.
    nora
    |> refute_has(css(".editor"))
    |> refute_has(css("#hologram-uncaught-error-overlay"))
    |> refute_has(css(".stop", text: "Ryokan"))
  end

  feature "closes the editor from its own button", %{session: session, trip: trip} do
    create_stop(trip, date: ~D[2026-03-28], name: "Haneda arrival")

    session
    |> sign_in(trip)
    |> click(css(".stop", text: "Haneda arrival"))
    |> assert_text(css(".ed-title"), "Haneda arrival")
    |> click(css(".ed-close"))
    # Gone, and the stop it was open on is still on the itinerary - closing is not deleting.
    |> refute_has(css(".editor"))
    |> assert_text(css(".lpanel"), "Haneda arrival")
  end

  feature "places nothing until armed, and Escape disarms", %{session: session, trip: trip} do
    session
    |> sign_in(trip)
    # Unarmed, a click on the map is a ping - and the ping appearing is what proves the click
    # was handled before the editor is looked for.
    |> click(css("#canvas"))
    |> assert_has(css(".ping"))
    |> refute_has(css(".editor"))
    # Faded, so the next ping is a new one.
    |> refute_has(css(".ping"))
    |> click(css(".addb"))
    |> assert_has(css(".addb.on"))
    |> send_keys([:escape])
    |> refute_has(css(".addb.on"))
    |> click(css("#canvas"))
    |> assert_has(css(".ping"))
    |> refute_has(css(".editor"))
    |> refute_has(css(".pin"))
  end

  # Backspaces rather than `fill_in/3`, whose clear fires no input event. Typing into an element
  # puts the caret after its text, so these take all of it.
  defp erase(session, query) do
    send_keys(session, query, List.duplicate(:backspace, 40))
  end
end
