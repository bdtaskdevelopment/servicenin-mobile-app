// Bangla translations for the cleanup sweep: auth, splash, services tab,
// widget subfolders, and any leftover static strings.
// Keys are the English source text; English mode falls back to the key.
const Map<String, String> extraBn = {
  // ── Dashboard review prompt ─────────────────────────────────
  'How was your service?': 'আপনার সেবা কেমন ছিল?',
  'Rate your recent booking': 'আপনার সাম্প্রতিক বুকিং রেটিং দিন',
  'Rate now': 'এখনই রেটিং দিন',

  // ── Rate service: "what went well" checklist ────────────────
  'Service Quality': 'কাজের মান',
  'Problem solved correctly, with good finishing':
      'সমস্যা সঠিকভাবে সমাধান ও কাজের ফিনিশিং',
  'Professionalism': 'আচরণ ও পেশাদারিত্ব',
  'Behaviour, politeness and cooperation with the customer':
      'কাস্টমারের সঙ্গে ব্যবহার, ভদ্রতা ও সহযোগিতা',
  'Punctuality': 'সময়ানুবর্তিতা',
  'Arriving at the scheduled time': 'নির্ধারিত সময়ে উপস্থিত হওয়া',
  'Technical Skill': 'দক্ষতা',
  'Job knowledge, skill and problem-solving ability':
      'কাজের জ্ঞান, দক্ষতা ও সমস্যা সমাধানের সক্ষমতা',
  'Cleanliness': 'পরিচ্ছন্নতা',
  'Keeping the area clean after the work': 'কাজ শেষে স্থান পরিষ্কার রাখা',
  'Reliability': 'বিশ্বস্ততা',
  'Working as promised and keeping commitments':
      'কথা অনুযায়ী কাজ করা ও প্রতিশ্রুতি রক্ষা',
  'Pricing Transparency': 'মূল্য ও স্বচ্ছতা',
  'A clear idea of the service charge and any extra costs':
      'সার্ভিস চার্জ ও অতিরিক্ত খরচ সম্পর্কে পরিষ্কার ধারণা দেওয়া',

  // ── Review gating (must pay before rating) ──────────────────
  'Please complete the payment before rating your provider':
      'সেবাদাতাকে রেটিং দেওয়ার আগে অনুগ্রহ করে পেমেন্ট সম্পন্ন করুন',
  'Complete your payment to leave a review':
      'রিভিউ দিতে আপনার পেমেন্ট সম্পন্ন করুন',

  // ── Payment chooser (job complete → pay) ────────────────────
  'Service complete!': 'সেবা সম্পন্ন হয়েছে!',
  'Choose how you’d like to pay': 'আপনি কীভাবে পরিশোধ করতে চান তা বেছে নিন',
  'Amount due': 'বকেয়া পরিমাণ',
  'Pay Online': 'অনলাইনে পরিশোধ',
  'Card, bKash, Nagad & more — pay now securely':
      'কার্ড, বিকাশ, নগদ ও আরও — এখনই নিরাপদে পরিশোধ করুন',
  'Pay Cash': 'নগদে পরিশোধ',
  'Hand cash to your provider — he’ll confirm it':
      'সেবাদাতাকে নগদ দিন — তিনি নিশ্চিত করবেন',
  'Maybe later': 'পরে করব',
  'Pay': 'পরিশোধ করুন',
  'in cash': 'নগদে',
  'Please hand': 'অনুগ্রহ করে দিন',
  'to your service provider. He’ll confirm it in his app, and you’ll get a receipt notification.':
      'আপনার সেবাদাতাকে। তিনি তার অ্যাপে নিশ্চিত করবেন, এবং আপনি একটি রসিদের নোটিফিকেশন পাবেন।',
  'Got it': 'বুঝেছি',
  'Done': 'সম্পন্ন',
  'Payment confirmed': 'পেমেন্ট নিশ্চিত হয়েছে',
  'Your provider confirmed your cash payment. Your booking is fully paid — thank you!':
      'আপনার সেবাদাতা আপনার নগদ পেমেন্ট নিশ্চিত করেছেন। আপনার বুকিং সম্পূর্ণ পরিশোধিত — ধন্যবাদ!',
  'Your provider confirmed your cash payment. Thank you!':
      'আপনার সেবাদাতা আপনার নগদ পেমেন্ট নিশ্চিত করেছেন। ধন্যবাদ!',

  // ── Phone / login (phone_view) ──────────────────────────────
  'Enter your phone number': 'আপনার ফোন নাম্বার দিন',
  'We\'ll send you an OTP to verify.': 'আমরা যাচাইয়ের জন্য একটি OTP পাঠাব।',
  'Mobile number': 'মোবাইল নাম্বার',
  'Only Bangladeshi numbers are supported.':
      'শুধুমাত্র বাংলাদেশি নাম্বার ইনপুট দিন',
  'Log in': 'লগইন করুন',
  'Login': 'লগইন',

  // ── Home service: bill summary ──────────────────────────────
  'Subtotal': 'সাবটোটাল',
  'VAT': 'ভ্যাট',
  'Service VAT': 'সার্ভিস ভ্যাট',
  'Item VAT': 'আইটেম ভ্যাট',
  'Round off': 'রাউন্ড অফ',
  'Promo discount': 'প্রোমো ছাড়',
  'Discount': 'ছাড়',
  'Total (incl. VAT)': 'মোট (ভ্যাটসহ)',

  // ── Home service booking errors ─────────────────────────────
  'No services selected': 'কোনো সার্ভিস নির্বাচন করা হয়নি',
  'Select a date & time slot': 'তারিখ ও সময় নির্বাচন করুন',
  'Enter a service address': 'সার্ভিস ঠিকানা দিন',

  // ── Home service: variant picker page ───────────────────────
  'From': 'শুরু',
  'Choose an option': 'একটি অপশন বাছাই করুন',
  // ── Home service: "Important Notes" gate before booking review ──
  'Important Notes': 'গুরুত্বপূর্ণ নোট',
  'Note for': 'নোট —',
  'I Understand': 'বুঝেছি',
  'Please review before you continue': 'এগিয়ে যাওয়ার আগে পড়ে নিন',
  // ── Home service: add-a-service sheet (edit order) — variant pick ──
  'selected': 'নির্বাচিত',

  // ── Home service: status stepper (aligned with the provider app) ──
  // Canonical step wording lives in core/utils/home_service_status.dart
  // instead of here — 'Assigned'/'Accepted'/'Completed' are shared .tr keys
  // used by other modules, so the stepper's Bangla text is kept separate
  // rather than overriding those keys' translation everywhere.
  'STATUS TIMELINE': 'স্ট্যাটাস টাইমলাইন',
  // ── Home service: invoice VAT breakdown toggle ──────────────
  'Including VAT': 'ভ্যাট সহ',
  'No updates yet.': 'এখনো কোনো আপডেট নেই।',
  'This booking was cancelled.': 'এই বুকিংটি বাতিল করা হয়েছে।',

  // ── Home service: category list page — description/terms/FAQ ─
  'Terms & Conditions': 'শর্তাবলী',

  // ── Exit-app confirmation ───────────────────────────────────
  'Are you sure?': 'আপনি কি নিশ্চিত?',
  'Do you want to exit the app?': 'আপনি কি অ্যাপ থেকে বের হতে চান?',
  'Yes': 'হ্যাঁ',
  'No': 'না',
  'By continuing you agree to the ': 'আপনি কি আমাদের ',
  'Terms': 'শর্তাবলী',
  ' and ': ' ও ',
  'Privacy Policy': 'গোপনীয়তা নীতি',
  '.': 'র সাথে একমত?',
  'New user? ': 'আপনার অ্যাকাউন্ট নেই? ',
  'Create an account': 'অ্যাকাউন্ট তৈরি করুন',

  // ── OTP (otp_view) ──────────────────────────────────────────
  'Enter OTP': 'OTP লিখুন',
  'A 6-digit code has been sent to ': 'একটি ৬-সংখ্যার কোড পাঠানো হয়েছে ',
  'Change number': 'নাম্বার পরিবর্তন করুন',
  'Resend code': 'কোড আবার পাঠান',
  'Didn\'t get the code?': 'কোড পাননি?',
  'Verify': 'যাচাই করুন',

  // ── Registration (registration_view) ────────────────────────
  'Create your account': 'অ্যাকাউন্ট তৈরি করুন',
  'Create an account with your details.':
      'আপনার তথ্য দিয়ে অ্যাকাউন্ট তৈরি করুন।',
  'Name': 'নাম',
  'Your Name': 'আপনার নাম',
  'Your full name': 'আপনার পূর্ণ নাম',
  'Phone number': 'ফোন নম্বর',
  'Your Phone Number': 'আপনার ফোন নাম্বার',
  'Email': 'ইমেইল',
  'Email (optional)': 'ইমেইল (ঐচ্ছিক)',
  'Ward Number': 'ওয়ার্ড নাম্বার',
  'Holding Number': 'হোল্ডিং নাম্বার',
  'Your ward number': 'আপনার ওয়ার্ড নাম্বার',
  'Your holding number': 'আপনার হোল্ডিং নাম্বার',
  'WARD NUMBER': 'ওয়ার্ড নাম্বার',
  'HOLDING NUMBER': 'হোল্ডিং নাম্বার',

  // ── Step: About ─────────────────────────────────────────────
  'Tell us about yourself': 'আপনার সম্পর্কে লিখুন',
  'You only need to do this once.': 'এটি একবারই করতে হবে।',
  'Enter your full name': 'আপনার সম্পূর্ণ নাম লিখুন',
  'Date of birth': 'জন্ম তারিখ',
  'Gender': 'লিঙ্গ',

  // ── Step: Location ──────────────────────────────────────────
  'Where do you live?': 'আপনি কোথায় থাকেন?',
  'We need this to bring services to your area.':
      'এই তথ্য আপনার এলাকায় সেবা পেতে দরকার।',
  'Division': 'বিভাগ',
  'District': 'জেলা',
  'Upazila / Thana': 'উপজেলা / থানা',
  'Union / Area': 'ইউনিয়ন / এরিয়া',
  'Select division': 'বিভাগ নির্বাচন করুন',
  'Select district': 'জেলা নির্বাচন করুন',
  'Select thana': 'থানা নির্বাচন করুন',
  'Select area': 'এরিয়া নির্বাচন করুন',
  'Use my current location': 'আমার বর্তমান অবস্থান ব্যবহার করুন',
  'Address (optional)': 'ঠিকানা (ঐচ্ছিক)',
  'Postcode': 'পোস্টকোড',

  // ── Step: Security ──────────────────────────────────────────
  'Secure your account': 'অ্যাকাউন্টটি সুরক্ষিত করুন',
  'Set a 4-digit PIN. You\'ll use it for your wallet and sensitive actions.':
      'একটি ৪-সংখ্যার PIN বানান। এটি ওয়ালেট ও সংবেদনশীল কাজে লাগবে।',
  'Set PIN': 'PIN বানান',
  'Confirm PIN': 'PIN নিশ্চিত করুন',
  'Biometric login': 'বায়োমেট্রিক লগইন',
  'Fingerprint or face unlock': 'আঙুলের ছাপ বা ফেস আনলক',
  'Notification alerts': 'নোটিফিকেশন অ্যালার্ট',
  'Alerts for blood and other services': 'রক্ত ও অন্যান্য সেবার জন্য সতর্কতা',

  // ── Auth shared widgets ─────────────────────────────────────
  'Search...': 'খুঁজুন...',
  'Select date of birth': 'জন্ম তারিখ নির্বাচন করুন',
  'Confirm': 'নিশ্চিত করুন',

  // ── Splash ──────────────────────────────────────────────────
  'Your city, your service': 'আপনার শহর, আপনার সেবা',

  // ── Services tab ────────────────────────────────────────────
  'All Services': 'সকল সেবা',
  'services · one account': 'টি সেবা · এক অ্যাকাউন্টে',

  // ── Service widgets ─────────────────────────────────────────
  'Available': 'উপলব্ধ',
  'Pending': 'অপেক্ষমাণ',
  'Video': 'ভিডিও',
  'Slot': 'স্লট',
  'Patient': 'রোগী',

  // ── Dashboard quick actions ─────────────────────────────────
  'Quick Actions': 'দ্রুত কাজ',
  'Reachable in two taps from anywhere.':
      'যেকোনো জায়গা থেকে দুই ট্যাপে পৌঁছানো যায়।',

  // ── Global widgets ──────────────────────────────────────────
  'See All': 'সব দেখুন',
  'Search here': 'এখানে খুঁজুন',

  // ── Healthcare: doctors, prescription, reviews ──────────────
  'All doctors': 'সব ডাক্তার',
  'No doctors found': 'কোনো ডাক্তার পাওয়া যায়নি',
  'No doctors found.': 'কোনো ডাক্তার পাওয়া যায়নি।',
  'Chief complaint': 'প্রধান সমস্যা',
  'Advice': 'পরামর্শ',
  'Investigations': 'পরীক্ষা-নিরীক্ষা',
  'Follow-up': 'ফলো-আপ',
  'Download': 'ডাউনলোড',
  'View invoice': 'ইনভয়েস দেখুন',
  'Rate your visit': 'আপনার সেবার মূল্যায়ন দিন',
  'How was your appointment?': 'আপনার সাক্ষাৎ কেমন ছিল?',
  'How was your appointment with': 'আপনার সাক্ষাৎ কেমন ছিল',
  'Submit review': 'রেটিং দিন',

  // ── Common labels (uppercase) ───────────────────────────────
  'AMBULANCE': 'অ্যাম্বুলেন্স',
  'PATIENT': 'রোগী',
  'RATING': 'রেটিং',
  'ratings': 'রেটিং',

  // ── Matchmaking: profile, preference, documents ─────────────
  'Register profile': 'প্রোফাইল নিবন্ধন করুন',
  'Update profile': 'প্রোফাইল আপডেট করুন',
  'Create your matchmaking profile': 'আপনার ম্যাচমেকিং প্রোফাইল তৈরি করুন',
  'Partner preference': 'সঙ্গীর পছন্দ',
  'Tell us who you\'re looking for': 'আপনি কেমন সঙ্গী খুঁজছেন বলুন',
  'Save preferences': 'পছন্দ সংরক্ষণ করুন',
  'Tap to add a profile photo': 'প্রোফাইল ছবি যোগ করতে ট্যাপ করুন',
  'Photo selected · tap to change': 'ছবি নির্বাচিত · পরিবর্তন করতে ট্যাপ করুন',
  'Make photo visible to other profiles': 'অন্যদের কাছে ছবি দৃশ্যমান করুন',
  'Choose PDF file': 'পিডিএফ ফাইল নির্বাচন করুন',
  'PDF only · uploaded for verification':
      'শুধুমাত্র পিডিএফ · যাচাইয়ের জন্য আপলোড করা হয়',

  // ── Jobs ────────────────────────────────────────────────────
  'Already applied': 'আগেই আবেদন করা হয়েছে',

  // ── Nagarik: ticket & grievance verification ────────────────
  'Ticket details': 'টিকিটের বিবরণ',
  'Ticket not found.': 'টিকিট পাওয়া যায়নি।',
  'Open chat': 'চ্যাট খুলুন',
  'Verify resolution': 'সমাধান যাচাই করুন',
  'The authority marked this resolved. Is it really fixed?':
      'কর্তৃপক্ষ এটি সমাধান হিসেবে চিহ্নিত করেছে। এটি কি সত্যিই ঠিক হয়েছে?',
  'Add a comment (optional)': 'একটি মন্তব্য যোগ করুন (ঐচ্ছিক)',
  'Add a proof photo (optional)': 'প্রমাণ হিসেবে ছবি যোগ করুন (ঐচ্ছিক)',
  'Proof photo added · tap to change':
      'প্রমাণ ছবি যোগ হয়েছে · পরিবর্তন করতে ট্যাপ করুন',
  'Confirm fixed': 'সমাধান নিশ্চিত',
  'Not fixed': 'সমাধান হয়নি',
  'Not verified': 'যাচাই করা হয়নি',
  'You verified this resolution': 'আপনি এই সমাধান যাচাই করেছেন',
  'Your proof photo': 'আপনার প্রমাণ ছবি',
  'Awaiting reporter verification.': 'রিপোর্টকারীর যাচাইয়ের অপেক্ষায়।',
  'What\'s wrong, how long it\'s been there…': 'সমস্যাটি কী, কতদিন ধরে আছে…',

  // ── Matchmaking subtitle ────────────────────────────────────
  'Set who you\'re looking for': 'আপনি কেমন সঙ্গী খুঁজছেন তা নির্ধারণ করুন',

  // ── Blood (donor) ───────────────────────────────────────────
  'Donors you\'ve connected with': 'যাদের সাথে আপনি যুক্ত হয়েছেন',
  'We\'ll send a one-time code to verify your account.':
      'আপনার অ্যাকাউন্ট যাচাই করতে আমরা একটি এককালীন কোড পাঠাব।',
  'You\'ll receive nearby blood requests': 'আপনি কাছাকাছি রক্তের অনুরোধ পাবেন',
  'You\'re paused — no requests for now':
      'আপনি বিরতিতে আছেন — এখন কোনো অনুরোধ নেই',
  'Sure, just message me a few days before. I\'m usually free on weekends.':
      'অবশ্যই, কয়েক দিন আগে আমাকে মেসেজ করুন। সাপ্তাহিক ছুটিতে আমি সাধারণত ফ্রি থাকি।',

  // ── Account / security ──────────────────────────────────────
  'Deleting is permanent. You\'ll lose access to every service tied to this account.':
      'মুছে ফেলা স্থায়ী। এই অ্যাকাউন্টের সাথে যুক্ত সব সেবার অ্যাক্সেস হারাবেন।',
  'ServiceNin connects you with independent providers (hospitals, technicians, coaching centers and more). Service quality, pricing and timing are the provider\'s responsibility.':
      'ServiceNin আপনাকে স্বাধীন সেবাদাতাদের (হাসপাতাল, টেকনিশিয়ান, কোচিং সেন্টার ও আরও) সাথে যুক্ত করে। সেবার মান, মূল্য ও সময় সেবাদাতার দায়িত্ব।',
};
