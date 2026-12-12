import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../../../contexts/AuthContext';
import Button from '../../../components/ui/Button';
import Input from '../../../components/ui/Input';
import { Checkbox } from '../../../components/ui/Checkbox';

const LoginForm = () => {
  const navigate = useNavigate();
  const { signIn } = useAuth();
  const [formData, setFormData] = useState({ email: '', password: '', rememberMe: true });
  const [errors, setErrors] = useState({});
  const [isLoading, setIsLoading] = useState(false);
  const [loginError, setLoginError] = useState('');

  const validateForm = () => {
    const next = {};
    if (!formData.email) next.email = 'Email is required';
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(formData.email)) next.email = 'Please enter a valid email address';
    if (!formData.password) next.password = 'Password is required';
    setErrors(next);
    return Object.keys(next).length === 0;
  };

  const handleInputChange = (event) => {
    const { name, value, type, checked } = event.target;
    setFormData((previous) => ({
      ...previous,
      [name]: type === 'checkbox' ? checked : value
    }));
    setErrors((previous) => ({ ...previous, [name]: '' }));
    setLoginError('');
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    if (!validateForm()) return;

    setIsLoading(true);
    setLoginError('');
    try {
      const { data, error } = await signIn(formData.email.trim(), formData.password);
      if (error) {
        setLoginError(error.message || 'Invalid email or password.');
        return;
      }
      if (!data?.user) {
        setLoginError('Authentication did not return a user session. Check your email confirmation settings.');
        return;
      }
      navigate('/dashboard', { replace: true });
    } catch (error) {
      setLoginError('Login failed. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div className="w-full max-w-md mx-auto">
      <form onSubmit={handleSubmit} className="space-y-6">
        <Input
          label="Email Address"
          type="email"
          name="email"
          placeholder="Enter your email"
          value={formData.email}
          onChange={handleInputChange}
          error={errors.email}
          required
          disabled={isLoading}
          autoComplete="username"
        />
        <Input
          label="Password"
          type="password"
          name="password"
          placeholder="Enter your password"
          value={formData.password}
          onChange={handleInputChange}
          error={errors.password}
          required
          disabled={isLoading}
          autoComplete="current-password"
        />
        <div className="flex items-center justify-between">
          <Checkbox
            label="Keep me signed in"
            name="rememberMe"
            checked={formData.rememberMe}
            onChange={handleInputChange}
            disabled={isLoading}
          />
        </div>
        {loginError && (
          <div role="alert" className="p-3 rounded-lg border border-red-300 bg-red-50 text-sm text-red-800">
            {loginError}
          </div>
        )}
        <Button type="submit" fullWidth disabled={isLoading}>
          {isLoading ? 'Signing in…' : 'Sign In'}
        </Button>
      </form>
    </div>
  );
};

export default LoginForm;
