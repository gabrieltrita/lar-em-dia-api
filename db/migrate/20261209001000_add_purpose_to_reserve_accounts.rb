class AddPurposeToReserveAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :reserve_accounts, :purpose, :string, null: false, default: "reserve"
  end
end
