require 'rails_helper'

RSpec.describe 'Admin::Users' do
  before { sign_in create(:user, :admin) }

  describe 'searching' do
    it 'shows an empty state when nobody matches', :aggregate_failures do
      create(:user, first_name: 'Ada')

      visit admin_users_path
      fill_in 'Full Name or Email', with: 'nobody-by-this-name'
      click_button 'Filter'

      expect(page).to have_text('No records found')
      expect(page).to have_no_text('Ada')
    end
  end

  describe 'creating a user' do
    before { visit new_admin_user_path }

    it 'saves the user and shows it', :aggregate_failures do
      fill_in 'First Name', with: 'Ada'
      fill_in 'Email', with: 'ada@example.com'
      fill_in 'Password', with: 'Password123@'
      fill_in 'Password Confirmation', with: 'Password123@'
      click_button 'Save'

      expect(page).to have_current_path(admin_user_path(User.find_by!(email: 'ada@example.com')))
      expect(page).to have_text('ada@example.com')
    end

    it 'shows why the user was not saved', :aggregate_failures do
      click_button 'Save'

      expect(page).to have_text("Email can't be blank")
      expect(page).to have_text("Password can't be blank")
    end
  end

  describe 'editing a user' do
    it 'offers no email or password field', :aggregate_failures do
      visit edit_admin_user_path(create(:user))

      expect(page).to have_field('First Name')
      expect(page).to have_no_field('Email')
      expect(page).to have_no_field('Password')
    end
  end
end
