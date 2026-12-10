class AddEntryWindowToWecomPlatformSessions < ActiveRecord::Migration[7.2]
  def change
    add_column :wecom_customer_service_platform_sessions, :entry_started_at, :datetime
    add_column :wecom_customer_service_platform_sessions, :entry_ended_at, :datetime
  end
end
