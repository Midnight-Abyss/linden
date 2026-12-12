import React from "react";
import { BrowserRouter, Routes as RouterRoutes, Route } from "react-router-dom";
import ScrollToTop from "components/ScrollToTop";
import ErrorBoundary from "components/ErrorBoundary";
import NotFound from "pages/NotFound";
import LoginPage from './pages/login';
import Dashboard from './pages/dashboard';
import CustomerManagement from './pages/customer-management';
import CustomerDetails from './pages/customer-details';
import LeadManagement from './pages/lead-management';
import RegisterPage from './pages/register';
import ProtectedRoute from './components/ProtectedRoute';

const Routes = () => (
  <BrowserRouter>
    <ErrorBoundary>
      <ScrollToTop />
      <RouterRoutes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="/register" element={<RegisterPage />} />
        <Route path="/" element={<ProtectedRoute><CustomerDetails /></ProtectedRoute>} />
        <Route path="/dashboard" element={<ProtectedRoute><Dashboard /></ProtectedRoute>} />
        <Route path="/customer-management" element={<ProtectedRoute><CustomerManagement /></ProtectedRoute>} />
        <Route path="/customer-details" element={<ProtectedRoute><CustomerDetails /></ProtectedRoute>} />
        <Route path="/lead-management" element={<ProtectedRoute><LeadManagement /></ProtectedRoute>} />
        <Route path="*" element={<NotFound />} />
      </RouterRoutes>
    </ErrorBoundary>
  </BrowserRouter>
);

export default Routes;
