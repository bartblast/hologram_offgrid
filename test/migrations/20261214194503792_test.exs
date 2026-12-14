defmodule Offgrid.Migrations.V20261214194503792Test do
  use Hologram.Test.MigrationCase, async: true, migration: Offgrid.Migrations.V20261214194503792

  # Each test gives a row with the fields it needs and compares what comes back. See
  # Hologram.Test.MigrationCase for the shape of a row and what raises.
  #
  # What the migration does to a row, given as the model had it before the migration:
  #
  #     assert up(Offgrid.Entities.Basemap, %{...}) == %{...}
  #
  # What a tab opened before the deploy gets for a row the migration left, given as the model has
  # it after the migration:
  #
  #     assert down(Offgrid.Entities.Basemap, %{...}) == %{...}
  #
  # For a migration that should keep everything, like a rename, a round trip, the two composed:
  #
  #     row = %{...}
  #
  #     assert up(Offgrid.Entities.Basemap, down(Offgrid.Entities.Basemap, row)) == row
end
