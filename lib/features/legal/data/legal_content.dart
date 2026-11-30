import '../models/legal_document.dart';

// ---------------------------------------------------------------------------
// Company particulars. These are the ONLY placeholders in the documents
// below — fill them in (and have the final text reviewed by counsel) before
// a production release. Everything else describes how the app and backend
// actually behave today (morning-only delivery, 8 PM IST cut-off, prepaid
// wallet, Razorpay payments, OTP login).
// ---------------------------------------------------------------------------

/// The platform/brand name shown throughout the app.
const legalBrandName = 'Freshoza';

/// Registered legal entity that operates the platform.
const legalCompanyName = '[Company Legal Name] Private Limited';

/// Registered office address of [legalCompanyName].
const legalRegisteredOffice = '[Registered office address, City, State – PIN]';

/// Customer support e-mail address.
const legalSupportEmail = 'support@[your-domain].in';

/// Grievance Officer (IT Rules, 2021 / Consumer Protection (E-Commerce)
/// Rules, 2020 / DPDP Act, 2023).
const legalGrievanceOfficerName = '[Grievance Officer name]';
const legalGrievanceEmail = 'grievance@[your-domain].in';

/// City whose courts have jurisdiction (Terms §17).
const legalJurisdictionCity = '[City]';

/// Date the current text took effect.
const legalLastUpdated = '1 December 2026';

// ---------------------------------------------------------------------------

const termsAndConditions = LegalDocument(
  type: LegalDocumentType.terms,
  title: 'Terms and Conditions',
  lastUpdated: legalLastUpdated,
  sections: [
    LegalSection(
      heading: '1. About $legalBrandName',
      clauses: [
        LegalClause(
          '1.1',
          '$legalBrandName delivers fresh milk, dairy products and daily essentials to your '
              'doorstep every morning, as one-time orders or recurring subscriptions.',
        ),
        LegalClause(
          '1.2',
          '$legalCompanyName ("**Company**"), a company incorporated under the Companies Act, '
              '2013, having its registered office at $legalRegisteredOffice, owns and operates '
              'the $legalBrandName mobile application and any related website (together, the '
              '"**Platform**").',
        ),
        LegalClause(
          '1.3',
          'In these Terms and Conditions, "**You**", "**Your**" or "**User**" means any person '
              'who accesses or uses the Platform, including a Customer, and "**We**", "**Us**" or '
              '"**Our**" means the Company.',
        ),
      ],
    ),
    LegalSection(
      heading: '2. Agreement between You and the Company',
      clauses: [
        LegalClause(
          '2.1',
          'These Terms and Conditions ("**Terms**") form a binding agreement between You and '
              'the Company. Please read them, together with Our Privacy Policy, before using '
              'the Platform. By creating an account, placing an order or otherwise using the '
              'Platform, You agree to these Terms and the Privacy Policy, which is incorporated '
              'here by reference. If You do not agree, please do not use the Platform.',
        ),
        LegalClause(
          '2.2',
          'You confirm that You are at least 18 years of age and competent to enter into a '
              'contract under the Indian Contract Act, 1872. If You use the Platform on behalf '
              'of a business, You confirm that You are authorised to bind that business to '
              'these Terms.',
        ),
        LegalClause(
          '2.3',
          'The Platform is currently available only in the serviceable areas shown in the '
              'app. We may add or withdraw areas at any time.',
        ),
      ],
    ),
    LegalSection(
      heading: '3. Definitions',
      clauses: [
        LegalClause(
          '3.1',
          '"**Applicable Law**" means all laws, rules and regulations in force in India that '
              'apply to the Platform and to these Terms, including the Information Technology '
              'Act, 2000, the Consumer Protection Act, 2019, the Consumer Protection '
              '(E-Commerce) Rules, 2020 and the Digital Personal Data Protection Act, 2023.',
        ),
        LegalClause(
          '3.2',
          '"**Customer**" means a User who places an order or creates a subscription on the '
              'Platform.',
        ),
        LegalClause(
          '3.3',
          '"**Products**" means the milk, dairy products and other goods listed for sale on '
              'the Platform from time to time.',
        ),
        LegalClause(
          '3.4',
          '"**Subscription**" means a standing instruction to deliver a Product on a '
              'recurring schedule (daily, alternate days, weekly or on chosen days of the '
              'week) until it is paused or stopped.',
        ),
        LegalClause(
          '3.5',
          '"**Wallet**" means the prepaid balance held in Your $legalBrandName account and '
              'used to pay for orders and Subscription deliveries.',
        ),
        LegalClause(
          '3.6',
          '"**Cut-off Time**" means the latest time, shown in the app (currently 8:00 PM IST '
              'on the day before delivery), by which an order, Subscription change, skip or '
              'pause must be made to apply to the next morning\'s delivery.',
        ),
      ],
    ),
    LegalSection(
      heading: '4. Your account',
      clauses: [
        LegalClause(
          '4.1',
          'You sign in with Your mobile number and a one-time password (OTP). You are '
              'responsible for keeping Your device and OTPs secure and for all activity on '
              'Your account.',
        ),
        LegalClause(
          '4.2',
          'You agree to give accurate details, including a complete delivery address, and to '
              'keep them up to date. We are not responsible for failed deliveries caused by an '
              'incorrect or incomplete address.',
        ),
        LegalClause(
          '4.3',
          'Tell Us immediately at $legalSupportEmail if You suspect any unauthorised use of '
              'Your account.',
        ),
      ],
    ),
    LegalSection(
      heading: '5. Products, prices and availability',
      clauses: [
        LegalClause(
          '5.1',
          'Product descriptions, images, weights and prices are shown in the app. Images are '
              'for illustration; the actual Product may vary slightly in appearance.',
        ),
        LegalClause(
          '5.2',
          'All prices are in Indian Rupees and include applicable taxes unless stated '
              'otherwise. Prices may change; the price that applies to a delivery is the price '
              'shown at the Cut-off Time for that delivery.',
        ),
        LegalClause(
          '5.3',
          'Products are subject to availability. If a Product is out of stock on a delivery '
              'day, that item will not be delivered and You will not be charged for it.',
        ),
      ],
    ),
    LegalSection(
      heading: '6. Orders and delivery',
      clauses: [
        LegalClause(
          '6.1',
          'We deliver in a single morning slot only (currently 6:00 AM – 8:00 AM). Delivery '
              'times are estimates and may be affected by weather, traffic or other events '
              'outside Our control.',
        ),
        LegalClause(
          '6.2',
          'An order placed before the Cut-off Time is delivered the next morning. Orders '
              'placed after the Cut-off Time are delivered on the following available day.',
        ),
        LegalClause(
          '6.3',
          'Please ensure the Product can be left safely at Your address (for example, a '
              'delivery bag or doorstep). Once a Product has been delivered to Your address, '
              'responsibility for it passes to You.',
        ),
      ],
    ),
    LegalSection(
      heading: '7. Subscriptions',
      clauses: [
        LegalClause(
          '7.1',
          'A Subscription runs on the schedule You choose, starting on the start date You '
              'select, and continues until You pause or stop it.',
        ),
        LegalClause(
          '7.2',
          'You may skip a delivery, pause a Subscription for a period or indefinitely, edit '
              'its quantity or schedule, or stop it at any time from the Schedule screen. '
              'Changes made after the Cut-off Time apply from the delivery after next.',
        ),
        LegalClause(
          '7.3',
          'Each Subscription delivery is paid from Your Wallet. If Your Wallet balance is '
              'not enough to cover a delivery at the Cut-off Time, that delivery may be put on '
              'hold until the Wallet is recharged.',
        ),
      ],
    ),
    LegalSection(
      heading: '8. Wallet and payments',
      clauses: [
        LegalClause(
          '8.1',
          'You can add money to Your Wallet using the payment methods offered in the app. '
              'Payments are processed by Our third-party payment gateway; We do not store Your '
              'card or bank account details.',
        ),
        LegalClause(
          '8.2',
          'Wallet balance can only be used on the Platform, does not earn interest and cannot '
              'be transferred to another account.',
        ),
        LegalClause(
          '8.3',
          'If a payment is debited from Your bank but not credited to Your Wallet, it will '
              'be credited or refunded to the original payment method once the payment '
              'gateway confirms its status, normally within 5–7 working days.',
        ),
      ],
    ),
    LegalSection(
      heading: '9. Cancellations, refunds and quality issues',
      clauses: [
        LegalClause(
          '9.1',
          'You may cancel an order or skip a Subscription delivery before the Cut-off Time '
              'at no charge. After the Cut-off Time the delivery is already being prepared and '
              'cannot be cancelled.',
        ),
        LegalClause(
          '9.2',
          'Because Our Products are perishable, they cannot be returned. If a Product is '
              'missing, damaged, leaking or not fit for consumption, report it through the app '
              'or at $legalSupportEmail within 24 hours of delivery. Where the issue is '
              'confirmed, We will credit the amount to Your Wallet or replace the Product.',
        ),
        LegalClause(
          '9.3',
          'Refunds for cancelled or undelivered items are credited to Your Wallet. You may '
              'ask for an unused Wallet balance to be refunded to the original payment method '
              'by contacting support.',
        ),
      ],
    ),
    LegalSection(
      heading: '10. Your conduct',
      clauses: [
        LegalClause(
          '10.1',
          'You agree not to:',
          bullets: [
            'use the Platform for any unlawful or fraudulent purpose;',
            'resell Products bought for personal use without Our written consent;',
            'interfere with, reverse-engineer or attempt to gain unauthorised access to the '
                'Platform or its systems;',
            'harass or abuse Our delivery partners or staff; or',
            'provide false information or impersonate any person.',
          ],
        ),
      ],
    ),
    LegalSection(
      heading: '11. Intellectual property',
      clauses: [
        LegalClause(
          '11.1',
          'The Platform, the $legalBrandName name and logo, and all content, software, '
              'designs and data on it are owned by or licensed to the Company and are protected '
              'by Applicable Law. You receive a limited, personal, non-transferable licence to '
              'use the Platform for its intended purpose only.',
        ),
      ],
    ),
    LegalSection(
      heading: '12. Limitation of liability',
      clauses: [
        LegalClause(
          '12.1',
          'To the extent permitted by Applicable Law, Our total liability for any claim '
              'relating to an order or delivery is limited to the amount You paid for the '
              'Product concerned.',
        ),
        LegalClause(
          '12.2',
          'We are not liable for indirect or consequential losses, or for any delay or '
              'failure caused by events beyond Our reasonable control, including natural '
              'disasters, strikes, government action or network outages.',
        ),
        LegalClause(
          '12.3',
          'Nothing in these Terms limits any right You have as a consumer under Applicable '
              'Law that cannot be excluded.',
        ),
      ],
    ),
    LegalSection(
      heading: '13. Indemnity',
      clauses: [
        LegalClause(
          '13.1',
          'You agree to indemnify the Company against any claims, losses or costs arising '
              'from Your breach of these Terms or Your misuse of the Platform.',
        ),
      ],
    ),
    LegalSection(
      heading: '14. Suspension and termination',
      clauses: [
        LegalClause(
          '14.1',
          'You may close Your account at any time by contacting support. Any unused Wallet '
              'balance will be refunded in accordance with clause 9.3.',
        ),
        LegalClause(
          '14.2',
          'We may suspend or terminate Your access to the Platform, after notice where '
              'practicable, if:',
          bullets: [
            'You breach these Terms or Applicable Law;',
            'We reasonably suspect fraudulent or abusive activity on Your account; or',
            'We are required to do so by law or by a competent authority.',
          ],
        ),
      ],
    ),
    LegalSection(
      heading: '15. Changes to these Terms',
      clauses: [
        LegalClause(
          '15.1',
          'We may update these Terms from time to time. The updated Terms will be published '
              'in the app with a new "Last updated" date and, for material changes, We will '
              'notify You in the app. Continuing to use the Platform after the update means You '
              'accept the updated Terms. Changes will not affect orders already placed.',
        ),
      ],
    ),
    LegalSection(
      heading: '16. Term',
      clauses: [
        LegalClause(
          '16.1',
          'These Terms apply for as long as You use the Platform or hold an account with Us.',
        ),
      ],
    ),
    LegalSection(
      heading: '17. Governing law and disputes',
      clauses: [
        LegalClause(
          '17.1',
          'These Terms are governed by the laws of India. Subject to Your rights as a '
              'consumer, the courts at $legalJurisdictionCity shall have exclusive jurisdiction '
              'over any dispute arising from them.',
        ),
      ],
    ),
    LegalSection(
      heading: '18. Grievance redressal and contact',
      clauses: [
        LegalClause(
          '18.1',
          'For help with an order, write to $legalSupportEmail.',
        ),
        LegalClause(
          '18.2',
          'If Your concern is not resolved, You may contact Our Grievance Officer, '
              '$legalGrievanceOfficerName, at $legalGrievanceEmail. We will acknowledge Your '
              'complaint within 48 hours and resolve it within one month of receipt.',
        ),
      ],
    ),
  ],
);

const privacyPolicy = LegalDocument(
  type: LegalDocumentType.privacy,
  title: 'Privacy Policy',
  lastUpdated: legalLastUpdated,
  sections: [
    LegalSection(
      heading: '1. About this policy',
      paragraphs: [
        '$legalBrandName is operated by $legalCompanyName, having its registered office at '
            '$legalRegisteredOffice (the "Company", "We", "Us" or "Our").',
        'This Privacy Policy explains what personal data We collect when You use the '
            '$legalBrandName mobile application and any related website (the "Platform"), why '
            'We collect it, who We share it with and the choices You have. It is published in '
            'accordance with the Information Technology Act, 2000 and the rules made under '
            'it, and the Digital Personal Data Protection Act, 2023 ("DPDP Act").',
        'In this policy, "You", "Your" or "User" means any person who uses the Platform.',
      ],
    ),
    LegalSection(
      heading: '2. Information we collect',
      clauses: [
        LegalClause(
          '2.1',
          '**Information You give Us**:',
          bullets: [
            'Your mobile number, used to create Your account and sign You in by OTP;',
            'Your name and e-mail address, if You add them;',
            'Your delivery address, including house/flat number, landmark and PIN code;',
            'Your orders, Subscriptions, schedules, skips and pauses; and',
            'messages You send to Our support team.',
          ],
        ),
        LegalClause(
          '2.2',
          '**Information collected automatically**:',
          bullets: [
            'device information such as model, operating system and app version;',
            'log and diagnostic data, such as crash reports and the time of requests; and',
            'Your device location, only when You allow it, to help You pin Your delivery '
                'address on the map.',
          ],
        ),
        LegalClause(
          '2.3',
          '**Payment information**: Wallet top-ups are processed by Our payment gateway '
              'partner. We receive the payment status, amount and a transaction reference, but '
              'never Your full card number, CVV, UPI PIN or net-banking password.',
        ),
      ],
    ),
    LegalSection(
      heading: '3. How we use your information',
      clauses: [
        LegalClause(
          '3.1',
          'We use Your personal data to:',
          bullets: [
            'create and secure Your account and verify Your identity by OTP;',
            'check whether We deliver to Your address and plan delivery routes;',
            'process Your orders, Subscriptions, Wallet top-ups and refunds;',
            'send You service messages, such as OTPs, order confirmations, low-balance alerts '
                'and delivery updates;',
            'respond to Your queries and complaints;',
            'prevent fraud and keep the Platform secure; and',
            'comply with Our legal, tax and accounting obligations.',
          ],
        ),
        LegalClause(
          '3.2',
          'We will only send You promotional messages if You have agreed to receive them, '
              'and You can opt out at any time.',
        ),
      ],
    ),
    LegalSection(
      heading: '4. Consent',
      paragraphs: [
        'By creating an account You consent to Us processing Your personal data for the '
            'purposes described in section 3. You may withdraw Your consent at any time by '
            'writing to $legalGrievanceEmail. Withdrawing consent does not affect processing '
            'already carried out, but We may no longer be able to provide the Platform to You.',
      ],
    ),
    LegalSection(
      heading: '5. Who we share it with',
      clauses: [
        LegalClause(
          '5.1',
          'We do not sell Your personal data. We share it only as needed with:',
          bullets: [
            'delivery partners, who receive Your name, phone number and address to deliver '
                'Your order;',
            'Our payment gateway partner, to process Wallet top-ups and refunds;',
            'cloud hosting, SMS and analytics providers who process data on Our behalf under '
                'contract; and',
            'government or law-enforcement authorities, where required by law.',
          ],
        ),
        LegalClause(
          '5.2',
          'Every service provider We use is bound to keep Your data confidential and use it '
              'only to provide its service to Us.',
        ),
      ],
    ),
    LegalSection(
      heading: '6. Data storage and retention',
      clauses: [
        LegalClause(
          '6.1',
          'Your data is stored on secure servers located in India.',
        ),
        LegalClause(
          '6.2',
          'We keep Your personal data for as long as Your account is active and afterwards '
              'only for as long as needed to meet legal, tax and accounting requirements or to '
              'resolve disputes. After that it is deleted or anonymised.',
        ),
      ],
    ),
    LegalSection(
      heading: '7. Security',
      paragraphs: [
        'We use reasonable security practices, including encryption in transit, access '
            'controls and secure token storage on Your device, to protect Your data. No system '
            'is completely secure; if We become aware of a personal data breach that affects '
            'You, We will notify You and the relevant authority as required by law.',
      ],
    ),
    LegalSection(
      heading: '8. Your rights',
      clauses: [
        LegalClause(
          '8.1',
          'Subject to Applicable Law, You have the right to:',
          bullets: [
            'access a summary of the personal data We hold about You;',
            'correct or update inaccurate or incomplete data;',
            'ask Us to erase Your data when it is no longer needed;',
            'withdraw Your consent;',
            'nominate another person to exercise these rights on Your behalf; and',
            'raise a grievance with Us and, if unresolved, with the Data Protection Board of '
                'India.',
          ],
        ),
        LegalClause(
          '8.2',
          'You can update most details in the app. For anything else, write to '
              '$legalGrievanceEmail.',
        ),
      ],
    ),
    LegalSection(
      heading: '9. Children',
      paragraphs: [
        'The Platform is meant for adults. We do not knowingly collect personal data from '
            'anyone under 18. If You believe a child has given Us personal data, contact Us '
            'and We will delete it.',
      ],
    ),
    LegalSection(
      heading: '10. Changes to this policy',
      paragraphs: [
        'We may update this Privacy Policy from time to time. The updated version will be '
            'published in the app with a new "Last updated" date, and We will notify You in the '
            'app of any material change.',
      ],
    ),
    LegalSection(
      heading: '11. Grievance Officer and contact',
      paragraphs: [
        'If You have any question or complaint about how We handle Your personal data, '
            'contact Our Grievance Officer:',
        '$legalGrievanceOfficerName\n$legalCompanyName\n$legalRegisteredOffice\n'
            'E-mail: $legalGrievanceEmail',
        'We will acknowledge Your complaint within 48 hours and resolve it within one month.',
      ],
    ),
  ],
);

LegalDocument legalDocumentFor(LegalDocumentType type) => switch (type) {
      LegalDocumentType.terms => termsAndConditions,
      LegalDocumentType.privacy => privacyPolicy,
    };
