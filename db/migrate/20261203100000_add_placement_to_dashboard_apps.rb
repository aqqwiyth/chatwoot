class AddPlacementToDashboardApps < ActiveRecord::Migration[7.2]
  def change
    add_column :dashboard_apps, :placement, :integer, null: false, default: 0
  end
end
