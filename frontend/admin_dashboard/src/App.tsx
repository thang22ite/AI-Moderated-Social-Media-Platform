import React, { useState, useMemo, useEffect } from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { ThemeProvider, createTheme, CssBaseline, Box, CircularProgress, Alert, Button } from '@mui/material';
import { Layout } from './components/Layout';
import { Dashboard } from './pages/Dashboard';
import { Users } from './pages/Users';
import { Comments } from './pages/Comments';
import { Posts } from './pages/Posts';
import { Stories } from './pages/Stories';
import { Reports } from './pages/Reports';
import { AIEvaluation } from './pages/AIEvaluation';
import { Login } from './pages/Login';
import { adminApi, clearAdminSession, getAdminSession } from './services/apiClient';

// Protected Route Component — verifies token & admin role with backend
const ProtectedLayout: React.FC<{
  darkMode: boolean;
  toggleDarkMode: () => void;
  children: React.ReactNode;
}> = ({ darkMode, toggleDarkMode, children }) => {
  const token = getAdminSession()?.access_token;
  const [attempt, setAttempt] = useState(0);
  const [authState, setAuthState] = useState<'checking' | 'authorized' | 'unauthorized' | 'retry'>(
    token ? 'checking' : 'unauthorized'
  );

  useEffect(() => {
    if (!token) {
      return;
    }
    let active = true;
    adminApi
      .getStats()
      .then(() => {
        if (active) setAuthState('authorized');
      })
      .catch((error: unknown) => {
        if (!active) return;
        const status = error instanceof Error && 'status' in error ? error.status : undefined;
        if (status !== 401 && status !== 403 && getAdminSession()) {
          setAuthState('retry');
          return;
        }
        clearAdminSession();
        setAuthState('unauthorized');
      });
    return () => {
      active = false;
    };
  }, [token, attempt]);

  if (!token || authState === 'unauthorized') {
    return <Navigate to="/login" replace />;
  }
  if (authState === 'retry') {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', alignItems: 'center', minHeight: '100vh' }}>
        <Alert severity="error" action={
          <Button color="inherit" onClick={() => {
            setAuthState('checking');
            setAttempt(value => value + 1);
          }}>Thử lại</Button>
        }>
          Chưa thể xác minh phiên quản trị.
        </Alert>
      </Box>
    );
  }
  if (authState === 'checking') {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', alignItems: 'center', minHeight: '100vh' }}>
        <CircularProgress />
      </Box>
    );
  }
  return (
    <Layout darkMode={darkMode} toggleDarkMode={toggleDarkMode}>
      {children}
    </Layout>
  );
};

export const App: React.FC = () => {
  const [darkMode, setDarkMode] = useState(false);

  const toggleDarkMode = () => {
    setDarkMode(!darkMode);
  };

  const theme = useMemo(
    () =>
      createTheme({
        palette: {
          mode: darkMode ? 'dark' : 'light',
          primary: {
            main: '#bc1888', // Instagram color tone
            light: darkMode ? '#bc188833' : '#bc188815',
            contrastText: '#fff',
          },
          secondary: {
            main: '#f09433', // Instagram warm tone
          },
          background: {
            default: darkMode ? '#121212' : '#f8f9fa',
            paper: darkMode ? '#1e1e1e' : '#ffffff',
          },
          divider: darkMode ? '#2d2d2d' : '#eceff1',
        },
        typography: {
          fontFamily: '"Outfit", "Inter", "Roboto", "Helvetica", "Arial", sans-serif',
          h4: {
            fontSize: '1.875rem',
            letterSpacing: '-0.02em',
          },
          h6: {
            letterSpacing: '-0.01em',
          },
          button: {
            textTransform: 'none',
          },
        },
        shape: {
          borderRadius: 12,
        },
        components: {
          MuiCard: {
            styleOverrides: {
              root: {
                backgroundImage: 'none',
                boxShadow: '0 4px 20px 0 rgba(0,0,0,0.05)',
              },
            },
          },
          MuiPaper: {
            styleOverrides: {
              root: {
                backgroundImage: 'none',
              },
            },
          },
          MuiButton: {
            styleOverrides: {
              root: {
                borderRadius: 8,
              },
            },
          },
        },
      }),
    [darkMode]
  );

  return (
    <ThemeProvider theme={theme}>
      <CssBaseline />
      <BrowserRouter>
        <Routes>
          {/* Public Login Route */}
          <Route path="/login" element={<Login />} />

          {/* Protected Admin Routes */}
          <Route
            path="/*"
            element={
              <ProtectedLayout darkMode={darkMode} toggleDarkMode={toggleDarkMode}>
                <Routes>
                  <Route path="/" element={<Dashboard />} />
                  <Route path="/users" element={<Users />} />
                  <Route path="/posts" element={<Posts />} />
                  <Route path="/stories" element={<Stories />} />
                  <Route path="/comments" element={<Comments />} />
                  <Route path="/reports" element={<Reports />} />
                  <Route path="/ai-evaluation" element={<AIEvaluation />} />
                  <Route path="*" element={<Navigate to="/" replace />} />
                </Routes>
              </ProtectedLayout>
            }
          />
        </Routes>
      </BrowserRouter>
    </ThemeProvider>
  );
};

export default App;
