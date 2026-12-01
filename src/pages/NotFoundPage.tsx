import { useNavigate } from 'react-router-dom';
import { SearchX } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { PillButton } from '../components/PillButton';

export function NotFoundPage() {
  const navigate = useNavigate();
  const { t } = useApp();

  return (
    <div className="flex h-full flex-col items-center justify-center p-6 text-center">
      <SearchX className="h-11 w-11 text-[var(--color-ink)]" />
      <h1 className="mt-3 text-xl font-semibold text-[var(--color-ink)]">
        {t('page_not_found')}
      </h1>
      <div className="mt-4">
        <PillButton
          label={t('back_to_home')}
          filled
          onClick={() => navigate('/')}
        />
      </div>
    </div>
  );
}
