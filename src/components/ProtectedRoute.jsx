import React from 'react';
import { Navigate } from 'react-router-dom';
import { useAuth } from '../contexts/AuthContext';

const ProtectedRoute = ({ children }) => {
  const { isAuthenticated, userProfile, profileLoading, loading } = useAuth();

  if (loading || (isAuthenticated && profileLoading)) {
    return <div className="min-h-screen flex items-center justify-center">Checking session…</div>;
  }

  if (!isAuthenticated) return <Navigate to="/login" replace />;
  if (userProfile?.is_active !== true) {
    return <Navigate to="/login" replace state={{ accountDisabled: true }} />;
  }
  return children;
};

export default ProtectedRoute;
