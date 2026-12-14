# Feature tests drive a real browser and are excluded by default: `mix test` runs the unit
# tests, `mix test --only feature` the browser ones. Hologram is set up for every run, and the
# browser is booted below only when feature tests are included, so the unit run stays fast.
ExUnit.start(exclude: [:feature])

# Compiles the app to JavaScript, restarts Hologram with its full supervisor tree, and gives
# this run databases of its own, which Hologram.Test.DatabaseCase and Hologram.Test.E2ECase
# lease one per test.
Hologram.Test.setup()

if :feature in ExUnit.configuration()[:include] do
  # Kill headless browsers orphaned by a hard-interrupted run. chromedriver launches Chrome
  # with --test-type=webdriver, so this matches only browsers Wallaby spawned, never a real
  # one. pkill is Unix-only, so the guard makes this a no-op rather than a crash elsewhere.
  case System.find_executable("pkill") do
    nil -> :ok
    pkill -> System.cmd(pkill, ["-f", "test-type=webdriver"])
  end

  {:ok, _apps} = Application.ensure_all_started(:wallaby)

  Application.put_env(:wallaby, :base_url, OffgridWeb.Endpoint.url())
end
