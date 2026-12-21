# Business Profile Design

Status: Phase 1 and Phase 2 built, not committed. Phase 2 covers the Settings chooser, All services ordering, and a Home "your tools" card with a prompt to choose when no type is saved. A full first-run screen is not built; the Home prompt replaces it.
Written for: the product owner and developers, to decide what each kind of user sees.

## 1. Problem
MONOVA is used by people with very different work: a family tracking money, a landlord with tenants, a hotel, a restaurant, a shop, and an organisation collecting fees. Showing every module to everyone makes the app harder to use. Each profile should see the modules it needs first.

## 2. Profiles
| Profile | Who | Main modules |
|---|---|---|
| Personal | Individuals and families | Ledger, loans, groups, vault, tools |
| Property owner | Landlords, PG owners | Property (rooms, tenants, rent), ledger, loans, vault, tools |
| Hotel or hostel | Hotels, guest houses | Property (rooms and stays), ledger, vault, tools, billing (later) |
| Restaurant | Food and beverage | Billing, tables and orders (later), stock, ledger, tools |
| Shop or mart | Retail shops, malls | Billing, stock, ledger, tools |
| Organisation | Schools, colleges, clubs | Fee plans, groups, ledger, vault, tools |

Farm records stay available from Personal and Property owner, since they were built for that use.

## 3. Rules
1. The profile only changes what is **shown first**. Every built module can still be reached from the settings or the full menu, so nothing is lost when the profile changes.
2. Changing the profile never deletes data.
3. A module that is not built yet is never shown, even if the profile lists it.
4. One profile per phone at first. A person who runs a shop and also a rental property uses a Shop or Property profile and opens the other modules from the full menu. Multiple profiles per person is a later decision.
5. The profile is stored on the device only. It is not sent anywhere.

## 4. Module status
Built now: ledger, loans, property, groups, farm, vault, tools.
Not yet shown: fees (model built, screens pending), billing, stock, tables.

## 5. Phases
1. **Model and storage:** profile kinds, module lists, saved choice, tests. (In progress.)
2. **Chooser and filtering:** Settings choice and All services ordering are built. Still to do: first-run choice and Home ordering.
3. **Shop billing:** item list, quick bill, payment mode, daily sales, stock counts. Works offline on one phone.
4. **Restaurant tables:** tables, open orders, bill split. Needs the cloud for several devices.
5. **Hotel check-in and room bills:** builds on the property module.
6. **Malls and multi-store:** many counters and branches, consolidated reports. Needs the cloud.

## 6. Open questions
1. Which profile is built first after Phase 2: shop billing, restaurant tables or hotel check-in?
2. GST invoice format for shops and restaurants: needs review before it is offered.
3. Thermal printer support: which models and connection (Bluetooth) to target.
4. Should a user be able to pick several profiles at once?
