class FundSummary
  def initialize(user, today: Date.current)
    @user = user
    @today = today
  end

  def to_h
    values = ReserveLedger.for_user(@user, purpose: "investment", today: @today).map { |ledger| [ ledger.account, ledger.value_on(@today) ] }
    {
      totals: values.sum(ReserveLedger::Value.empty) { |_account, value| value }.to_h,
      accounts: values.map { |account, value| ReserveAccountBlueprint.render_as_hash(account).merge(value.to_h) },
      rates_as_of: InterestRate.latest(:cdi)&.rate_on
    }
  end
end
