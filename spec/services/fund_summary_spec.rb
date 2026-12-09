require "rails_helper"

RSpec.describe FundSummary do
  it "has no funds and no rate date before anything is recorded or imported" do
    expect(described_class.new(create(:user)).to_h).to eq(
      totals: { gross_cents: 0, net_cents: 0, invested_cents: 0, yield_cents: 0, tax_cents: 0 }, accounts: [], rates_as_of: nil
    )
  end
end
