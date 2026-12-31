require 'rails_helper'

RSpec.describe 'Admin::Users' do
  let(:admin) { create(:user, :admin) }

  before { sign_in admin }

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
      patch admin_user_path(user), params: { user: { first_name: 'Grace', email: '' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response).to render_template(:edit)
      expect(response.body).to include('Email can&#39;t be blank')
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
    it 'keeps an employee out', :aggregate_failures do
      sign_in create(:user)

      expect { post admin_users_path, params: { user: { email: 'ada@example.com', password: 'Password123@' } } }
        .not_to change { User.exists?(email: 'ada@example.com') }

      expect(response).to redirect_to(root_path)
    end
  end
end
