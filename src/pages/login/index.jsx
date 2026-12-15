import React, { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../../contexts/AuthContext';
import WelcomeHeader from './components/WelcomeHeader';
import LoginForm from './components/LoginForm';
import SecurityBadges from './components/SecurityBadges';

const LoginPage = () => {
  const navigate = useNavigate();
  const { isAuthenticated, userProfile, profileLoading, loading, signOut } = useAuth();

  useEffect(() => {
    if (!loading && !profileLoading && isAuthenticated && userProfile?.is_active === true) {
      navigate('/dashboard', { replace: true });
    }
  }, [isAuthenticated, userProfile?.is_active, profileLoading, loading, navigate]);

  if (loading || (isAuthenticated && profileLoading)) {
    return <div className="min-h-screen flex items-center justify-center">Checking session…</div>;
  }

  return (
    <div className="min-h-screen bg-background">
      <div className="flex items-center justify-center min-h-screen px-4 py-8">
        <div className="w-full max-w-lg">
          <div className="bg-surface rounded-2xl shadow-modal border border-border p-8">
            {isAuthenticated && userProfile?.is_active !== true && (
              <div role="alert" className="mb-4 rounded-lg border border-red-200 bg-red-50 p-4 text-sm text-red-800">
                Your CRM account is inactive or its profile could not be verified. Access to CRM data is disabled.
                <button
                  type="button"
                  onClick={() => { void signOut(); }}
                  className="ml-2 font-semibold underline"
                >
                  Sign out
                </button>
              </div>
            )}
            <WelcomeHeader />
            <LoginForm />
            <SecurityBadges />
          </div>
          <div className="text-center mt-6">
            <p className="text-xs text-text-secondary">
              © {new Date().getFullYear()} Mini CRM. All rights reserved.
            </p>
          </div>
        </div>
      </div>
    </div>
  );
};

export default LoginPage;
