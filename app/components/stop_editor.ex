defmodule Offgrid.Components.StopEditor do
  @moduledoc """
  The right-hand panel for one stop: its name, description, day, time and comments. Name and
  description are saved when you pause typing and when you leave the field, so there is no save
  button. An empty name is not saved: the field says so, and leaving it brings the saved name
  back. An empty description removes it.

  Another browser can delete the stop while the panel is open, so the content sits behind
  `{%if @stop}`. The box itself shows for `@stop || @away`, so a stop deleted from this panel
  still slides out after its row is gone.
  """

  use Hologram.Component
  use Hologram.DB

  alias Hologram.Auth.RoleGrant
  alias Offgrid.Components.TripCalendar
  alias Offgrid.Entities.Comment
  alias Offgrid.Entities.Stop
  alias Offgrid.MemberColor
  alias Offgrid.Presence
  alias Offgrid.Queries
  alias Offgrid.Utils.CSS
  alias Offgrid.Utils.DateFormat

  # Half-hourly through the part of the day an itinerary actually uses.
  @times Enum.map(16..40, &Time.new!(div(&1, 2), rem(&1, 2) * 30, 0))

  prop :away, :boolean, default: false
  derived :comments, [Comment], fn stop_id -> comments_query(stop_id) end
  prop :editing, :map, default: %{}
  derived :grants, [RoleGrant], fn trip_id -> members_query(trip_id) end
  derived :stop, Stop, fn stop_id -> stop_query(stop_id) end
  prop :stop_id, :string
  prop :trip_id, :string
  prop :tz_offset, :integer, default: 0
  prop :user_id, :string

  # The panel keeps its state from one stop to the next, so the comment draft remembers which
  # stop it was typed under.
  state :draft, :string, default: ""
  state :draft_stop_id, :string, default: nil

  # What you type into the name or description, as %{error:, field:, saved:, stop_id:, value:},
  # held until the field loses focus. The input shows it rather than the saved row, since a
  # render between two saves would otherwise put the saved text back under your cursor. It names
  # its stop for the same reason the draft does.
  state :typed, :map, default: nil

  def template do
    ~HOLO"""
    {%if @stop || @away}
    <div class={CSS.class(["editor", away: @away])}>
      {%if @stop}
      <div class="ed-head">
        <div>
          <div class="ed-title">{@stop.name}</div>
          <div class="ed-sub">{DateFormat.day_label(@stop.date)}</div>
        </div>

        <button
          class="ed-close"
          type="button"
          aria-label="Close"
          $click={action: :close_stop, target: "page"}
        >
          <svg viewBox="0 0 12 12" aria-hidden="true">
            <path d="M3.2 3.2 L8.8 8.8 M8.8 3.2 L3.2 8.8" />
          </svg>
        </button>
      </div>

      {%for field <- [:name, :description]}
        <label>{field_label(field)} {%for person <- others_in(@editing, @stop_id, field, @grants, @user_id)}<b class={"tag " <> person.color}>{person.initials}</b>{/for}</label>
        <input
          id={"stop_#{field}"}
          class={CSS.class(["inp", busy: busy?(@editing, @stop_id, field, @user_id)])}
          value={shown_value(@typed, @stop, field)}
          aria-invalid={if error_for(@typed, @stop_id, field) do "true" end}
          aria-describedby={if error_for(@typed, @stop_id, field) do "stop_#{field}_error" end}
          $change={:type_field, field: field}
          $change.debounce(400)="save_field"
          $focus={action: :field_focused, target: "page", params: %{field: field}}
          $blur={action: :field_blurred, target: "page"}
          $blur="leave_field"
          $key_down.escape="leave_field"
        />
        {%if error_for(@typed, @stop_id, field)}
          <p class="err" id={"stop_#{field}_error"} role="alert">{error_for(@typed, @stop_id, field)}</p>
        {/if}
      {/for}

      <label>Day</label>
      <TripCalendar cid="trip_calendar" date={@stop.date} stop_id={@stop_id} trip_id={@trip_id} />

      <label>Time</label>
      <div class="times">
        <button type="button" class={CSS.class(on: same_time?(nil, @stop.time))} $click={:set_time, time: nil}>—</button>

        {%for time <- times()}
          <button type="button" class={CSS.class(on: same_time?(time, @stop.time))} $click={:set_time, time: time}>
            {DateFormat.time_label(time)}
          </button>
        {/for}
      </div>

      <label>{field_label(:comment)} {%for person <- others_in(@editing, @stop_id, :comment, @grants, @user_id)}<b class={"tag " <> person.color}>{person.initials}</b>{/for}</label>
      {%for remark <- remarks(@comments, @grants, @user_id)}
        <div class="cmt">
          <b><i class={remark.color}></i>{remark.comment.author.name} · {DateFormat.clock(remark.comment.created_at, @tz_offset)}</b>
          <p>{remark.comment.body}</p>
        </div>
      {/for}
      <input
        id="stop_comment"
        class={CSS.class(["inp", busy: busy?(@editing, @stop_id, :comment, @user_id)])}
        placeholder="Add a comment…"
        value={draft_for(@draft, @draft_stop_id, @stop_id)}
        $change={:edit_draft}
        $key_down.enter="add_comment"
        $focus={action: :field_focused, target: "page", params: %{field: :comment}}
        $blur={action: :field_blurred, target: "page"}
      />

      <div class="ed-foot">
        <button
          class="danger"
          type="button"
          $click={action: :delete_stop, target: "page", params: %{id: @stop_id}}
        >Delete stop</button>
      </div>
      {/if}
    </div>
    {/if}
    """
  end

  # Enter with nothing typed adds no comment.
  def action(:add_comment, _params, component) do
    state = component.state
    draft = draft_for(state.draft, state.draft_stop_id, component.props.stop_id)

    if String.trim(draft) == "" do
      component
    else
      %{
        author_id: component.props.user_id,
        body: draft,
        stop_id: component.props.stop_id
      }
      |> Comment.new()
      |> DB.create!()

      put_state(component, :draft, "")
    end
  end

  def action(:edit_draft, params, component) do
    put_state(component, draft: params.event.value, draft_stop_id: component.props.stop_id)
  end

  # Leaving the field saves what is left and lets the input show the row again, so an empty name
  # gives way to the saved one. Escape closes the panel without taking focus out of the field,
  # so it leaves the field too. The save still waiting for a pause then finds nothing to do.
  def action(:leave_field, _params, component) do
    component
    |> save_typed()
    |> put_state(:typed, nil)
  end

  # A pause in the typing.
  def action(:save_field, _params, component) do
    save_typed(component)
  end

  # Clearing the time is as valid as setting one - an untimed stop sinks to the end of its day.
  def action(:set_time, params, component) do
    DB.update!(Stop, component.props.stop_id, %{time: params.time})

    component
  end

  # A keystroke only shows. The message stays until the next save, so it doesn't flicker while
  # you retype.
  def action(:type_field, params, component) do
    stop_id = component.props.stop_id

    put_state(component, :typed, %{
      error: error_for(component.state.typed, stop_id, params.field),
      field: params.field,
      saved: false,
      stop_id: stop_id,
      value: params.event.value
    })
  end

  # The input takes a quieter border while somebody else is in it - the tag beside the label
  # says who.
  defp busy?(editing, stop_id, field, user_id) do
    editing
    |> Presence.on_field(stop_id, field)
    |> Enum.any?(&(&1.id != user_id))
  end

  # A comment whose author is not in the browser yet is left out, since each one shows a name.
  # Ids are time-ordered too, so they break a tie between comments left in the same
  # millisecond.
  defp comments_query(stop_id) do
    Comment
    |> filter(stop_id == ^stop_id and author.id != nil)
    |> include(author)
    |> sort([created_at, id])
  end

  # A draft typed under another stop is not this stop's.
  defp draft_for(draft, stop_id, stop_id), do: draft

  defp draft_for(_draft, _draft_stop_id, _stop_id), do: ""

  defp error_for(%{error: error, field: field, stop_id: stop_id}, stop_id, field), do: error

  defp error_for(_typed, _stop_id, _field), do: nil

  defp field_label(:comment), do: "Comments"

  defp field_label(:description), do: "Description"

  defp field_label(:name), do: "Name"

  defp members_query(trip_id), do: Queries.members(trip_id)

  # Everyone but you with this field of this stop focused, each with their colour.
  defp others_in(editing, stop_id, field, grants, user_id) do
    for person <- Presence.on_field(editing, stop_id, field), person.id != user_id do
      Map.put(person, :color, MemberColor.of(grants, user_id, person.id))
    end
  end

  # Each comment with its author's colour, or the neutral dot for somebody not on the trip.
  defp remarks(comments, grants, user_id) do
    for comment <- comments do
      color =
        case MemberColor.of(grants, user_id, comment.author_id) do
          "" -> "off"
          color -> color
        end

      %{color: color, comment: comment}
    end
  end

  # A refused name says what it needs. Anything else the person can't fix by typing.
  defp save(component, stop_id, field, value) do
    case DB.update(Stop, stop_id, %{field => value}) do
      {:ok, _stop} ->
        put_state(component, :typed, %{component.state.typed | error: nil, saved: true})

      {:error, %{name: _reasons}} ->
        put_state(component, [:typed, :error], "Give the stop a name.")

      {:error, _reason} ->
        put_state(component, [:typed, :error], "This change couldn't be saved.")
    end
  end

  # Writes only what was typed since the last save, so leaving the field after one writes
  # nothing, and doesn't undo what somebody else wrote since. A stop deleted elsewhere while you
  # typed has nothing to save into.
  defp save_typed(component) do
    save_typed(component, component.state.typed, component.derived.stop)
  end

  defp save_typed(
         component,
         %{field: field, saved: false, stop_id: stop_id, value: value},
         %{id: stop_id}
       ) do
    save(component, stop_id, field, stored_value(field, value))
  end

  defp save_typed(component, _typed, _stop), do: component

  # Time.compare/2 rather than ==: a time read from the database carries microseconds
  # (~T[09:00:00.000000]) and one built here does not, so the structs differ for one moment.
  defp same_time?(nil, nil), do: true

  defp same_time?(nil, _selected), do: false

  defp same_time?(_time, nil), do: false

  defp same_time?(time, selected), do: Time.compare(time, selected) == :eq

  defp shown_value(%{field: field, stop_id: stop_id, value: value}, %{id: stop_id}, field),
    do: value

  defp shown_value(_typed, stop, field), do: Map.get(stop, field)

  defp stop_query(stop_id) do
    Stop
    |> filter(id == ^stop_id)
    |> one()
  end

  # An emptied description is a stop without one. An empty name stays empty, so the write is
  # refused and the field says why.
  defp stored_value(:description, ""), do: nil

  defp stored_value(_field, value), do: value

  defp times, do: @times
end
