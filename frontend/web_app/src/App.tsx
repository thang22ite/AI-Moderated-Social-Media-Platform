import { useMemo, useState, type ReactNode } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { Box, CircularProgress, CssBaseline, ThemeProvider } from '@mui/material';
import { AuthProvider, useAuth } from './context/AuthContext';
import { getAppTheme } from './theme';
import MainLayout from './components/MainLayout';
import LoginPage from './pages/LoginPage';
import SignupPage from './pages/SignupPage';
import FeedPage from './pages/FeedPage';
import ExplorePage from './pages/ExplorePage';
import ReelsPage from './pages/ReelsPage';
import SearchPage from './pages/SearchPage';
import ChatsPage from './pages/ChatsPage';
import ProfilePage from './pages/ProfilePage';

function ProtectedRoute({ children }: { children: ReactNode }) {
  const { user, loading } = useAuth();
  if (loading) {
    return (
      <Box sx={{ minHeight: '100vh', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!user) return <Navigate to="/login" replace />;
  return <>{children}</>;
}

function AppRoutes({ mode, onToggleMode }: { mode: 'light' | 'dark'; onToggleMode: () => void }) {
  const { user } = useAuth();
  const [refreshKey, setRefreshKey] = useState(0);

  return (
    <Routes>
      <Route path="/login" element={user ? <Navigate to="/" replace /> : <LoginPage />} />
      <Route path="/signup" element={user ? <Navigate to="/" replace /> : <SignupPage />} />

      <Route
        path="/*"
        element={
          <ProtectedRoute>
            <MainLayout
              mode={mode}
              onToggleMode={onToggleMode}
              onPostCreated={() => setRefreshKey((k) => k + 1)}
            >
              <Routes>
                <Route path="/" element={<FeedPage refreshKey={refreshKey} />} />
                <Route path="/explore" element={<ExplorePage />} />
                <Route path="/reels" element={<ReelsPage />} />
                <Route path="/search" element={<SearchPage />} />
                <Route path="/chats" element={<ChatsPage />} />
                <Route path="/profile/:userId" element={<ProfilePage />} />
                <Route path="*" element={<Navigate to="/" replace />} />
              </Routes>
            </MainLayout>
          </ProtectedRoute>
        }
      />
    </Routes>
  );
}

export default function App() {
  const [mode, setMode] = useState<'light' | 'dark'>(() => {
    return (localStorage.getItem('ig_web_theme') as 'light' | 'dark') || 'light';
  });

  const toggleMode = () => {
    setMode((prev) => {
      const next = prev === 'light' ? 'dark' : 'light';
      localStorage.setItem('ig_web_theme', next);
      return next;
    });
  };

  const theme = useMemo(() => getAppTheme(mode), [mode]);

  return (
    <ThemeProvider theme={theme}>
      <CssBaseline />
      <AuthProvider>
        <BrowserRouter>
          <AppRoutes mode={mode} onToggleMode={toggleMode} />
        </BrowserRouter>
      </AuthProvider>
    </ThemeProvider>
  );
}
