require 'rails_helper'

RSpec.describe 'Admin::Users' do
  let(:admin) { create(:user, :admin) }

  before { sign_in admin }

  describe 'GET /admin/users' do
    def role_query_count
      count = 0
      counter = ->(*, payload) { count += 1 if payload[:sql].include?('"roles"') && !payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') { get admin_users_path }
      count
    end

    it 'runs no extra role queries for a longer list', :aggregate_failures do
      get admin_users_path
      short_list = role_query_count
      users = create_list(:user, 3)

      expect(role_query_count).to eq(short_list)
      expect(response.body).to include(*users.map { |user| edit_admin_user_path(user) })
    end
  end

  describe 'POST /admin/users' do
    let(:valid_params) { { first_name: 'Ada', email: 'ada@example.com', password: 'Password123@' } }

    it 'creates the user and redirects to it', :aggregate_failures do
      expect { post admin_users_path, params: { user: valid_params } }.to change(User, :count).by(1)

      expect(response).to redirect_to(admin_user_path(User.find_by!(email: 'ada@example.com')))
    end

    it 'renders the form again with 422 when the record is invalid', :aggregate_failures do
      expect { post admin_users_path, params: { user: valid_params.merge(email: '') } }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response).to render_template(:new)
    end
  end

  describe 'PATCH /admin/users/:id' do
    let(:user) { create(:user, first_name: 'Ada') }

    it 'updates the user and redirects to it', :aggregate_failures do
      patch admin_user_path(user), params: { user: { first_name: 'Grace' } }

      expect(response).to redirect_to(admin_user_path(user))
      expect(user.reload.first_name).to eq('Grace')
    end

    it 'renders the form again with 422 when the record is invalid', :aggregate_failures do
      user.update_column(:email, 'not-an-email') # rubocop:disable Rails/SkipsModelValidations

      patch admin_user_path(user), params: { user: { first_name: 'Grace' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response).to render_template(:edit)
      expect(response.body).to include('Email is invalid')
      expect(user.reload.first_name).to eq('Ada')
    end
  end

  describe 'DELETE /admin/users/:id' do
    it 'redirects a Turbo request to the list', :aggregate_failures do
      user = create(:user)

      delete admin_user_path(user), headers: { 'Accept' => 'text/vnd.turbo-stream.html, text/html' }

      expect(response).to redirect_to(admin_users_path)
      expect(User.exists?(user.id)).to be(false)
    end
  end

  describe 'authorization' do
    let(:boss) { create(:user).tap { |user| user.add_role(:super_admin) } }
    let(:other_admin) { create(:user, :admin) }

    it 'ignores email and password changes on update', :aggregate_failures do
      user = create(:user)

      patch admin_user_path(user), params: { user: { first_name: 'Grace', email: 'new@example.com', password: 'Changed123@' } }

      expect(user.reload.first_name).to eq('Grace')
      expect(user.unconfirmed_email).to be_nil
      expect(user.valid_password?('Password123@')).to be(true)
    end

    it 'keeps an admin from editing or deleting a super_admin or another admin', :aggregate_failures do
      [boss, other_admin].each do |target|
        expect { patch admin_user_path(target), params: { user: { first_name: 'Hijacked' } } }
          .not_to change { target.reload.first_name }
        get edit_admin_user_path(target)
        expect(response).to redirect_to(root_path)
        delete admin_user_path(target)
        expect(User.exists?(target.id)).to be(true)
      end
    end

    it 'lets an admin edit their own name but not delete themselves', :aggregate_failures do
      patch admin_user_path(admin), params: { user: { first_name: 'Grace' } }
      delete admin_user_path(admin)

      expect(admin.reload.first_name).to eq('Grace')
    end

    it 'lets a super_admin edit and delete an admin', :aggregate_failures do
      sign_in boss

      patch admin_user_path(other_admin), params: { user: { first_name: 'Grace' } }
      expect(other_admin.reload.first_name).to eq('Grace')

      delete admin_user_path(other_admin)
      expect(User.exists?(other_admin.id)).to be(false)
    end

    it 'offers no edit link for a user the admin may not edit', :aggregate_failures do
      get admin_user_path(boss)
      expect(response.body).not_to include(edit_admin_user_path(boss))

      get admin_users_path
      expect(response.body).not_to include(edit_admin_user_path(boss))
      expect(response.body).to include(edit_admin_user_path(admin))
    end

    it 'keeps an employee out', :aggregate_failures do
      sign_in create(:user)

      expect { post admin_users_path, params: { user: { email: 'ada@example.com', password: 'Password123@' } } }
        .not_to change { User.exists?(email: 'ada@example.com') }

      expect(response).to redirect_to(root_path)
    end
  end
end
