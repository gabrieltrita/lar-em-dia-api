class PortfolioPolicy < ApplicationPolicy
  def show? = true
  def history? = true
  def funds? = true
  def net_worth? = true
  def income? = true
  def simulation? = true
end
