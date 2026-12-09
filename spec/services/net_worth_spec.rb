require "rails_helper"

RSpec.describe NetWorth do
  let(:user) { create(:user) }
  let(:today) { Date.new(2026, 11, 12) }

  def net_worth
    described_class.new(user: user, today: today).to_h
  end

  it "keeps manual values flat and splits them into their own groups" do
    { crypto: 30_000, international_stock: 50_000, etf: 20_000 }.each do |kind, cents|
      account = create(:reserve_account, :fund, kind: kind, cdi_percent_bps: nil, tax_exempt: false, user: user)
      create(:reserve_movement, user: user, account: account, kind: :anchor, moved_on: Date.new(2026, 1, 5), amount_cents: cents)
    end

    expect(net_worth[:allocation]).to eq([
      { group: "etfs", value_cents: 20_000, share_bps: 2_000 },
      { group: "international_stocks", value_cents: 50_000, share_bps: 5_000 },
      { group: "crypto", value_cents: 30_000, share_bps: 3_000 }
    ])
    expect(net_worth[:totals]).to eq(contributed_cents: 100_000, value_cents: 100_000, gain_cents: 0)
  end

  it "is empty without transactions or accounts" do
    expect(net_worth).to eq(totals: { contributed_cents: 0, value_cents: 0, gain_cents: 0 }, classes: [], allocation: [], history: [])
  end

  it "adds the portfolio, the reserve and the investment accounts by class, month by month" do
    load_interest_rates
    position = create(:investment_position, user: user, asset: create(:asset, :fii, ticker: "HGLG11"))
    create(:investment_transaction, user: user, position: position, quantity: 10, price_cents: 1_000, traded_on: Date.new(2026, 10, 5))
    create(:asset_quote, asset: position.asset, quoted_on: Date.new(2026, 11, 11), close_cents: 1_200)
    itsa = create(:investment_position, user: user, asset: create(:asset, ticker: "ITSA4"))
    create(:investment_transaction, user: user, position: itsa, quantity: 1, price_cents: 1_000, traded_on: Date.new(2026, 11, 3))
    reserve = create(:reserve_account, kind: :idle, user: user)
    create(:reserve_movement, user: user, account: reserve, kind: :anchor, moved_on: Date.new(2026, 9, 1), amount_cents: 50_000)
    vgbl = create(:reserve_account, :fund, kind: :vgbl, tax_exempt: false, user: user)
    create(:reserve_movement, user: user, account: vgbl, kind: :anchor, moved_on: Date.new(2026, 11, 3), amount_cents: 100_000)

    result = net_worth

    expect(result[:classes].pluck(:key)).to eq(%w[stock fii reserve vgbl])
    expect(result[:classes].first).to eq(key: "stock", contributed_cents: 1_000, value_cents: 1_000, gain_cents: 0)
    expect(result[:classes].second).to eq(key: "fii", contributed_cents: 10_000, value_cents: 12_000, gain_cents: 2_000)
    expect(result[:classes].last).to include(contributed_cents: 100_000)
    expect(result[:classes].last[:value_cents]).to be > 100_000
    expect(result[:allocation].pluck(:group)).to eq(%w[national_stocks fiis pension])
    expect(result[:allocation].first).to eq(group: "national_stocks", value_cents: 1_000, share_bps: 88)
    expect(result[:totals][:value_cents]).to eq(result[:classes].sum { |item| item[:value_cents] })
    expect(result[:history].pluck(:month)).to eq(%w[2026-09 2026-10 2026-11])
    expect(result[:history].first).to eq(month: "2026-09", contributed_cents: 50_000, value_cents: 50_000,
      classes: { "reserve" => { contributed_cents: 50_000, value_cents: 50_000 } })
    expect(result[:history].second[:classes]["fii"]).to eq(contributed_cents: 10_000, value_cents: 10_000)
  end
end
