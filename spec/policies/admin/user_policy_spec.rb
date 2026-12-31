require 'rails_helper'

RSpec.describe Admin::UserPolicy do
  let(:admin) { create(:user, :admin) }
  let(:super_admin) { create(:user).tap { |user| user.add_role(:super_admin) } }
  let(:employee) { create(:user) }

  def allowed?(actor, record, action)
    described_class.new(actor, record).public_send(:"#{action}?")
  end

  %i[edit update destroy].each do |action|
    it "lets an admin #{action} an employee but no admin or super_admin", :aggregate_failures do
      expect(allowed?(admin, employee, action)).to be(true)
      expect(allowed?(admin, create(:user, :admin), action)).to be(false)
      expect(allowed?(admin, super_admin, action)).to be(false)
    end

    it "lets a super_admin #{action} anyone and an employee #{action} nobody", :aggregate_failures do
      expect(allowed?(super_admin, admin, action)).to be(true)
      expect(allowed?(employee, create(:user), action)).to be(false)
    end
  end

  it 'lets an admin edit but not destroy themselves', :aggregate_failures do
    expect(allowed?(admin, admin, :update)).to be(true)
    expect(allowed?(admin, admin, :destroy)).to be(false)
  end
end
