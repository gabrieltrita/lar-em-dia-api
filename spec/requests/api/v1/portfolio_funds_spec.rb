require "rails_helper"

RSpec.describe "Portfolio funds", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_headers(user) }
  let(:fund) { create(:reserve_account, :fund, user: user, cdi_percent_bps: 10_500) }

  around { |example| travel_to(Date.new(2026, 11, 12)) { example.run } }

  before do
    load_interest_rates
    create(:reserve_movement, user: user, account: fund, kind: :anchor, moved_on: Date.new(2026, 10, 1), amount_cents: 1_000_000)
    create(:reserve_account, user: user)
  end

  it "requires authentication" do
    get "/api/v1/portfolio/funds"

    expect(response).to have_http_status(:unauthorized)
  end

  it "lists only the investment fund accounts, valued today" do
    get "/api/v1/portfolio/funds", headers: headers

    expect(response).to have_http_status(:ok)
    expect(json.dig("data", "accounts").pluck("id")).to eq([ fund.id ])
    expect(json.dig("data", "accounts", 0)).to include("kind" => "fund", "purpose" => "investment", "invested_cents" => 1_000_000, "tax_cents" => 0)
    expect(json.dig("data", "totals", "gross_cents")).to be > 1_000_000
    expect(json.dig("data", "totals", "net_cents")).to eq(json.dig("data", "totals", "gross_cents"))
    expect(json.dig("data", "rates_as_of")).to eq("2026-11-11")
  end

  it "shows the net worth by class with the funds and the reserve" do
    get "/api/v1/portfolio/net_worth", headers: headers

    expect(response).to have_http_status(:ok)
    expect(json.dig("data", "classes").pluck("key")).to eq(%w[fund])
    expect(json.dig("data", "totals", "contributed_cents")).to eq(1_000_000)
    expect(json.dig("data", "history").last["classes"].keys).to eq(%w[fund])
  end

  it "keeps the funds out of the emergency reserve" do
    get "/api/v1/reserve", headers: headers

    expect(json.dig("data", "accounts").pluck("id")).not_to include(fund.id)
    expect(json.dig("data", "totals", "gross_cents")).to eq(0)
  end

  it "adds the funds to the investments of the balance projection" do
    get "/api/v1/projection", params: { from: "2026-11", months: 2 }, headers: headers

    months = json.dig("data", "months")
    expect(months.pluck("reserve_cents")).to eq([ 0, 0 ])
    expect(months.first["investments_value_cents"]).to be > 1_000_000
    expect(months.last["investments_value_cents"]).to be > months.first["investments_value_cents"]
    expect(months.first["net_worth_cents"]).to eq(months.first["closing_cents"] + months.first["investments_value_cents"])
  end
end
