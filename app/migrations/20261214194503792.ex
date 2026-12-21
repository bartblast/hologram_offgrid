defmodule Offgrid.Migrations.V20261214194503792 do
  @moduledoc false

  use Hologram.Migration

  create_entity_type Offgrid.Entities.Basemap do
    add_attribute :max_lat, :float
    add_attribute :max_lng, :float
    add_attribute :min_lat, :float
    add_attribute :min_lng, :float
    add_attribute :name, :string
    add_attribute :slug, :string, unique: true
  end

  create_entity_type Offgrid.Entities.Comment do
    add_attribute :body, :string
    add_relationship :author, Offgrid.Entities.User
    add_relationship :stop, Offgrid.Entities.Stop
  end

  create_entity_type Offgrid.Entities.Sketch do
    add_attribute :color, :string
    add_attribute :path, :string
    add_relationship :author, Offgrid.Entities.User
    add_relationship :trip, Offgrid.Entities.Trip
  end

  create_entity_type Offgrid.Entities.Stop do
    add_attribute :date, :date
    add_attribute :description, :string, optional: true
    add_attribute :lat, :float, optional: true
    add_attribute :lng, :float, optional: true
    add_attribute :name, :string
    add_attribute :time, :time, optional: true
    add_relationship :trip, Offgrid.Entities.Trip
  end

  create_entity_type Offgrid.Entities.Trip do
    add_attribute :ends_on, :date
    add_attribute :name, :string
    add_attribute :starts_on, :date
    add_relationship :basemap, Offgrid.Entities.Basemap
    add_role :member
    add_role :organizer, extends: [:member], granted_to: :creator
  end

  create_entity_type Offgrid.Entities.User do
    add_attribute :email, :string, unique: true
    add_attribute :name, :string
    add_attribute :password_hash, :string, server_only: true
  end

  set_user_entity_type Offgrid.Entities.User
end
