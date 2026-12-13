import React from 'react';
import { Chip } from '@mui/material';
import { Warning as WarningIcon } from '@mui/icons-material';
import type { ModerationStatus } from '../services/apiClient';

interface ModerationScoreChipProps {
  score: number;
  status?: ModerationStatus | string;
  bold?: boolean;
}

const statusToChipColor: Record<string, 'error' | 'warning' | 'success' | 'default'> = {
  blocked: 'error',
  manual_review: 'warning',
  approved: 'success',
  pending: 'default',
};

export const ModerationScoreChip: React.FC<ModerationScoreChipProps> = ({
  score,
  status,
  bold = false,
}) => {
  const color = (status && statusToChipColor[status]) || 'default';
  const showWarning = status === 'blocked';

  return (
    <Chip
      label={`${score}%`}
      color={color}
      size="small"
      sx={bold ? { fontWeight: 700 } : undefined}
      icon={showWarning ? <WarningIcon fontSize="small" /> : undefined}
    />
  );
};
