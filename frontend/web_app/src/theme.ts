import { createTheme } from '@mui/material/styles';

export const getAppTheme = (mode: 'light' | 'dark') =>
  createTheme({
    palette: {
      mode,
      primary: {
        main: '#0095f6',
      },
      secondary: {
        main: '#e1306c',
      },
      background:
        mode === 'light'
          ? { default: '#fafafa', paper: '#ffffff' }
          : { default: '#000000', paper: '#121212' },
    },
    typography: {
      fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
      button: {
        textTransform: 'none',
        fontWeight: 600,
      },
    },
    shape: {
      borderRadius: 10,
    },
    components: {
      MuiButton: {
        styleOverrides: {
          root: {
            borderRadius: 8,
          },
        },
      },
      MuiCard: {
        styleOverrides: {
          root: {
            boxShadow: 'none',
            border: mode === 'light' ? '1px solid #dbdbdb' : '1px solid #262626',
          },
        },
      },
    },
  });
