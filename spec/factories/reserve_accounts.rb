FactoryBot.define do
  factory :reserve_account do
    user
    name { "Tesouro Selic" }
    kind { :selic_treasury }

    trait :cdb do
      name { "CDB liquidez diária" }
      kind { :cdb }
      cdi_percent_bps { 10_000 }
    end

    trait :fund do
      name { "BTG AUVP Infra CDI FIRF" }
      kind { :fund }
      purpose { :investment }
      cdi_percent_bps { 10_000 }
      tax_exempt { true }
    end
  end
end
