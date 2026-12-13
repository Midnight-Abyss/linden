import React, { createContext, useContext, useEffect, useRef, useState } from 'react';
import { supabase } from '../lib/supabase';

const AuthContext = createContext(null);

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (!context) throw new Error('useAuth must be used within AuthProvider');
  return context;
};

export const AuthProvider = ({ children }) => {
  const [user, setUser] = useState(null);
  const [userProfile, setUserProfile] = useState(null);
  const [loading, setLoading] = useState(true);
  const [profileLoading, setProfileLoading] = useState(false);
  const sessionVersionRef = useRef(0);
  const currentUserIdRef = useRef(null);

  const loadProfile = async (userId, expectedVersion = sessionVersionRef.current) => {
    if (
      !userId ||
      expectedVersion !== sessionVersionRef.current ||
      currentUserIdRef.current !== userId
    ) {
      return;
    }
    setProfileLoading(true);
    try {
      const { data, error } = await supabase
        .from('user_profiles')
        .select('id,email,full_name,role,is_active,created_at,updated_at')
        .eq('id', userId)
        .single();
      if (error) throw error;
      if (sessionVersionRef.current === expectedVersion) setUserProfile(data);
    } catch (error) {
      console.error('Profile load error:', error);
      if (sessionVersionRef.current === expectedVersion) setUserProfile(null);
    } finally {
      if (sessionVersionRef.current === expectedVersion) setProfileLoading(false);
    }
  };

  useEffect(() => {
    let active = true;
    let authEventReceived = false;

    const applySession = (session) => {
      const expectedVersion = ++sessionVersionRef.current;
      const nextUser = session?.user ?? null;
      currentUserIdRef.current = nextUser?.id ?? null;
      setUser(nextUser);
      setLoading(false);
      if (nextUser) {
        // Defer Supabase queries until after its synchronous auth callback returns.
        setTimeout(() => {
          if (active && sessionVersionRef.current === expectedVersion) {
            void loadProfile(nextUser.id, expectedVersion);
          }
        }, 0);
      } else {
        setUserProfile(null);
        setProfileLoading(false);
      }
    };

    const { data: { subscription } } = supabase.auth.onAuthStateChange(
      (_event, session) => {
        authEventReceived = true;
        applySession(session);
      }
    );

    supabase.auth.getSession()
      .then(({ data: { session }, error }) => {
        if (!active || authEventReceived) return;
        if (error) console.error('Session restore error:', error);
        applySession(session);
      })
      .catch((error) => {
        if (!active) return;
        console.error('Session restore error:', error);
        setLoading(false);
      });

    return () => {
      active = false;
      subscription.unsubscribe();
    };
  }, []);

  const signIn = async (email, password) => {
    const { data, error } = await supabase.auth.signInWithPassword({ email, password });
    return { data, error };
  };

  const signUp = async (email, password, metadata = {}) => {
    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: {
        data: {
          full_name: typeof metadata.full_name === 'string' ? metadata.full_name : ''
        }
      }
    });
    return { data, error };
  };

  const signOut = async () => {
    const { error } = await supabase.auth.signOut();
    if (!error) {
      // Invalidate any profile request started by the previous session.
      sessionVersionRef.current += 1;
      currentUserIdRef.current = null;
      setUser(null);
      setUserProfile(null);
      setProfileLoading(false);
    }
    return { error };
  };

  const updateProfile = async (updates = {}) => {
    if (!user) return { error: { message: 'No user logged in' } };
    const keys = Object.keys(updates);
    if (keys.some((key) => key !== 'full_name') ||
        (updates.full_name !== undefined && typeof updates.full_name !== 'string')) {
      return { error: { message: 'Only the profile full_name field can be changed here.' } };
    }

    const { data, error } = await supabase
      .from('user_profiles')
      .update({ full_name: updates.full_name })
      .eq('id', user.id)
      .select('id,email,full_name,role,is_active,created_at,updated_at')
      .single();

    if (!error) setUserProfile(data);
    return { data, error };
  };

  const value = {
    user,
    userProfile,
    loading,
    profileLoading,
    signIn,
    signUp,
    signOut,
    updateProfile,
    refreshProfile: () => loadProfile(user?.id),
    isAuthenticated: Boolean(user)
  };

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
};
