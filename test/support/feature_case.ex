defmodule Offgrid.FeatureCase do
  @moduledoc """
  The case for tests that drive a real browser against the running app.

      defmodule Offgrid.Features.SomethingTest do
        use Offgrid.FeatureCase, async: false

        feature "adds a stop", %{session: session} do
          trip = create_trip()

          session
          |> sign_in(trip)
          |> click(css(".addb"))
          |> click(css("#canvas"))
          |> assert_text(css(".ed-title"), "New stop")
        end
      end

  Every test here is tagged `:feature`, which the default `mix test` run excludes -
  `mix test --only feature` runs them.

  A test needing more than one browser says so with `@sessions 2` and receives
  `%{sessions: [one, two]}` in place of `%{session: session}`.

  `visit` is Hologram's, which takes a page module rather than a URL and waits for the
  client runtime to finish mounting. `assert_text/3` and `refute_has/2` are
  `Offgrid.FeatureHelpers`' - the first stays pipeable, the second returns as soon as the
  element is absent instead of always waiting out `:max_wait_time`.
  """

  use ExUnit.CaseTemplate

  alias Hologram.Test.FeatureHelpers

  using opts do
    quote do
      # Gives each test an empty database of its own, and the browsers Wallaby starts carry
      # the test's request token so their requests reach it.
      use Hologram.Test.E2ECase, unquote(opts)

      ExUnit.Case.register_attribute(__MODULE__, :sessions)

      @moduletag :feature

      # Wallaby.Browser.tap/2 taps an element, and would otherwise be ambiguous with
      # Kernel.tap/2.
      import Kernel, except: [tap: 2]

      import Hologram.Test.FeatureHelpers
      import Offgrid.FeatureHelpers

      import Wallaby.Browser,
        except: [
          assert_text: 3,
          refute_has: 2,
          visit: 2
        ]

      import Wallaby.Feature
      import Wallaby.Query, except: [count: 1]

      setup context do
        FeatureHelpers.start_sessions(context)
      end
    end
  end
end
