/// Privacy notice shown before first use. DRAFT — have it reviewed for the
/// countries/schools where Postura is used before release (DECISIONS.md D-017).
///
/// Bump [kPrivacyVersion] whenever the meaning changes: every user is asked to
/// accept again, and the accepted version is stored in `profiles`.
const kPrivacyVersion = '2026-12-29';

class NoticeSection {
  const NoticeSection(this.title, this.body);
  final String title;
  final String body;
}

const kPrivacyIntro =
    'Postura helps you keep a healthy posture using a small motion sensor worn '
    'as a necklace. Please read how your data is handled.';

const kPrivacySections = [
  NoticeSection(
    'What stays on your phone',
    'Raw motion readings from the sensor are processed on your phone and are '
        'never uploaded. Minute-by-minute detail is kept on the phone only and '
        'deleted after 90 days.',
  ),
  NoticeSection(
    'What is uploaded',
    'When you are signed in, Postura backs up and syncs: daily posture '
        'summaries (score, time in good / warning / slouch posture, hourly '
        'breakdown, times of slouch alerts), sessions, your daily reflections, '
        'your profile (name, occupation, birth year and sex if you enter them), your '
        'account email, and basic sensor info (name, model, firmware). Data is '
        'stored with our cloud provider, Supabase.',
  ),
  NoticeSection(
    'Who can see it',
    'Only you — unless you join an organization such as a class or team. '
        'Then its teachers, coaches and admins can view your posture '
        'summaries, sessions, reflections and profile name. This starts only '
        'after you join with a code or accept an invitation. They can never '
        'change or delete your data, and when you leave the organization their '
        'access ends immediately.',
  ),
  NoticeSection(
    'Not a medical device',
    'Postura gives general posture feedback. It does not diagnose or treat any '
        'condition. If you have pain or a medical concern, talk to a health '
        'professional.',
  ),
  NoticeSection(
    'Your choices',
    'You can leave any organization at any time in Settings, sign out, and ask '
        'your organization admin or the Postura team to delete your account '
        'and cloud data.',
  ),
  NoticeSection(
    'Children and students',
    'If you are under the age at which you can consent to data processing in '
        'your country, a parent or guardian must agree to this notice for you.',
  ),
];

const kConsentAgree = 'I have read and agree to the privacy notice.';
const kConsentAge =
    'I am old enough to agree myself, or my parent/guardian has agreed.';

/// Shown when joining an organization (code or invitation).
String orgShareConsent(String orgName) =>
    'Teachers, coaches and admins of "$orgName" will be able to view your '
    'posture summaries, sessions, reflections and profile name. They cannot '
    'change or delete your data. You can leave at any time in Settings.';
