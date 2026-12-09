class NetWorth
  MAX_MONTHS = PortfolioHistory::MAX_MONTHS
  CLASSES = %w[stock fii etf international_stock crypto reserve fund cdb selic_treasury fixed_rate vgbl pgbl savings idle].freeze
  ALLOCATION_GROUPS = {
    "national_stocks" => %w[stock], "fiis" => %w[fii], "etfs" => %w[etf], "international_stocks" => %w[international_stock],
    "crypto" => %w[crypto], "fixed_income" => %w[fund cdb selic_treasury fixed_rate savings idle], "pension" => %w[vgbl pgbl]
  }.freeze
  BPS = 10_000

  Slice = Data.define(:contributed_cents, :value_cents) do
    def self.empty = new(contributed_cents: 0, value_cents: 0)

    def +(other) = with(contributed_cents: contributed_cents + other.contributed_cents, value_cents: value_cents + other.value_cents)

    def to_h = { contributed_cents: contributed_cents, value_cents: value_cents, gain_cents: value_cents - contributed_cents }
  end

  def self.class_of(account)
    account.for_reserve? ? "reserve" : account.kind
  end

  def initialize(user:, today: Date.current)
    @user = user
    @today = today
  end

  def to_h
    rows = history
    current = rows.empty? ? {} : rows.last[:slices]
    {
      totals: current.values.sum(Slice.empty).to_h,
      classes: current.map { |key, slice| { key: key, **slice.to_h } },
      allocation: allocation(current),
      history: rows.map { |row| month_json(row) }
    }
  end

  private

  def history
    first = [ *positions.flat_map(&:transactions).map(&:traded_on), *ledgers.flat_map { |ledger| ledger.account.movements.map(&:moved_on) } ].min
    return [] unless first

    month_ends = month_ends_since(first)
    states = positions.to_h { |position| [ position, PositionLedger.new(position.transactions).states_on(month_ends) ] }
    month_ends.each_with_index.map { |month_end, index| { month_end: month_end, slices: slices_on(month_end, index, states) } }
  end

  def slices_on(month_end, index, states)
    slices = Hash.new { |hash, key| hash[key] = Slice.empty }
    states.each do |position, list|
      state = list[index]
      slices[position.asset.asset_type] += Slice.new(contributed_cents: state.contributed_cents, value_cents: market_value(position, state, month_end))
    end
    ledgers.each do |ledger|
      value = ledger.value_on(month_end)
      slices[self.class.class_of(ledger.account)] += Slice.new(contributed_cents: value.invested_cents, value_cents: value.net_cents)
    end
    slices.reject { |_key, slice| slice == Slice.empty }.sort_by { |key, _slice| CLASSES.index(key) }.to_h
  end

  def allocation(current)
    values = ALLOCATION_GROUPS.transform_values { |keys| keys.sum { |key| current.fetch(key, Slice.empty).value_cents } }.select { |_group, cents| cents.positive? }
    total = values.values.sum
    values.map { |group, cents| { group: group, value_cents: cents, share_bps: (cents * BPS / total.to_r).round } }
  end

  def month_json(row)
    {
      month: row[:month_end].strftime("%Y-%m"),
      contributed_cents: row[:slices].values.sum(&:contributed_cents),
      value_cents: row[:slices].values.sum(&:value_cents),
      classes: row[:slices].transform_values { |slice| { contributed_cents: slice.contributed_cents, value_cents: slice.value_cents } }
    }
  end

  def positions
    @positions ||= @user.investment_positions.includes(:asset, :transactions).to_a
  end

  def ledgers
    @ledgers ||= ReserveLedger.for_user(@user, purpose: ReserveAccount.purposes.keys, today: @today)
  end

  def closes
    @closes ||= AssetQuote.month_end_closes(positions.map(&:asset_id), @today).group_by(&:asset_id).transform_values do |quotes|
      quotes.sort_by(&:quoted_on)
    end
  end

  def market_value(position, state, month_end)
    close = closes.fetch(position.asset_id, []).reverse_each.find { |quote| quote.quoted_on <= month_end }
    close ? state.quantity * close.close_cents : state.cost_cents
  end

  def month_ends_since(first)
    start = [ first.beginning_of_month, (@today << (MAX_MONTHS - 1)).beginning_of_month ].max
    Array.new(((@today.year * 12) + @today.month) - ((start.year * 12) + start.month) + 1) do |offset|
      [ (start >> offset).end_of_month, @today ].min
    end
  end
end
