"""Rebuild the four offline codebook tables from the repository root.

Debian iso-codes supplies the geographic keys. Babel 2.18 provides
Unicode CLDR country labels, month forms and language population shares.
This script does not check whether a Wikipedia article exists.
"""
import csv, json
from babel import Locale, localedata
from babel.core import get_global

def iso(part):
    key = '3166-' + part
    return json.load(open('/usr/share/iso-codes/json/iso_' + key + '.json'))[key]

def write(name, header, rows):
    with open('inst/wiki/' + name + '.csv', 'w', encoding='utf8', newline='') as f:
        out = csv.writer(f, lineterminator='\n')
        out.writerow(header.split())
        out.writerows(sorted(rows))

en = Locale.parse('en')
# The first column identifies the Wikipedia subdomain. Each value holds
# alternative level-two headings separated by a vertical bar.
sections = dict(line.split(':') for line in """en:Events
nl:Gebeurtenissen
fr:Événements|Evénements|Évènements|Evènements|Événement|Évènement|Chronologie|Faits marquants
de:Ereignisse|Chronik
es:Acontecimientos|Eventos
pt:Eventos|Acontecimentos
it:Eventi
sv:Händelser
da:Begivenheder
fi:Tapahtumia
no:Hendelser|Begivenheter
pl:Wydarzenia|Wydarzenia w Polsce
ru:События
uk:Події
cs:Události
sk:Udalosti
ro:Evenimente
hu:Események
tr:Olaylar
id:Peristiwa
ms:Peristiwa
vi:Sự kiện
ca:Esdeveniments
cy:Digwyddiadau
is:Atburðir
sq:Ngjarje
sl:Dogodki
sw:Matukio
ka:მოვლენები|ღონისძიებები
hy:Իրադարձություններ
az:Hadisələr
be:Падзеі
ur:واقعات
ta:நிகழ்வுகள்
ml:സംഭവങ്ങൾ
te:సంఘటనలు
mr:घटना
kn:ಘಟನೆಗಳು
gu:ઘટનાઓ
pa:ਘਟਨਾਵਾਂ
el:Γεγονότα
he:אירועים|אירועים בולטים
ar:أحداث|الأحداث
ja:出来事|できごと
zh:大事記|大事记|大事紀|大事時序|大事时序|事件
ko:사건
hi:घटनाएँ|घटनाएं
bn:ঘটনাবলি|ঘটনাবলী
ckb:ڕووداوەکان
ha:Abubuwan da suka faru
pnb:واقعات
ps:پېښې
th:เหตุการณ์
fa:رویدادها
sr:Догађаји
hr:Događaji
bg:Събития
et:Sündmused
lt:Įvykiai
lv:Notikumi""".splitlines())
# Inherit the national choice except for these regional defaults.
overrides = {'CA-QC':'fr','BE-WAL':'fr','ES-CT':'ca','ES-IB':'ca','CH-GE':'fr','CH-FR':'fr','CH-JU':'fr','CH-NE':'fr','CH-VD':'fr','CH-VS':'fr','CH-TI':'it','US-PR':'es','GB-WLS':'cy','IN-TN':'ta','IN-WB':'bn','IN-KL':'ml','IN-KA':'kn','IN-MH':'mr','IN-GJ':'gu','IN-PB':'pa','IN-AP':'te','IN-TG':'te'}
def default(c):
    """Prefer a national official language, then the largest speaker share."""
    langs = get_global('territory_languages').get(c, {})
    def score(l):
        x = langs[l]
        return (x['official_status'] in ('official','de_facto_official'), x['population_percent'])
    lang = max(langs, key=score, default='').split('_')[0]
    return {'nb':'no','fil':'tl'}.get(lang,lang)

countries = {r['alpha_2']:default(r['alpha_2']) for r in iso('1')}
print('Country defaults without a built-in parser:',
      {c: l for c, l in countries.items() if l not in sections})
write('countries','country name language',((c,en.territories[c],l) for c,l in countries.items()))
write('regions','region name language',((r['code'],r['name'],overrides.get(r['code'],countries[r['code'][:2]])) for r in iso('2')))
def months(l):
    localedata._cache.clear()  # isolate mutable standalone month aliases
    loc = Locale.parse({'no':'nb', 'pnb':'pa_Arab'}.get(l, l))
    extra = {'bn': {1: 'জানুয়ারি', 2: 'ফেব্রুয়ারি'}, 'ha': {4: 'Afrilu'},
             'ps': {5: 'مې', 8: 'اګسټ', 9: 'سپټمبر'}, 'pnb': {5: 'مئی'}}
    result = []
    for i in range(1,13):
        aliases = {loc.months[k]['wide'][i] for k in ['format','stand-alone']}
        if i in extra.get(l, {}):
            aliases.add(extra[l][i])
        if l == 'ha':
            aliases.update(prefix + name for name in list(aliases) for prefix in ['ga ', 'ga watan '])
        result.append('|'.join(sorted(aliases)))
    return result
write('languages','language name section '+' '.join('m'+str(i) for i in range(1,13)),
      ([l,{'pnb': 'Western Punjabi'}.get(l,en.languages.get(l,l)),sections.get(l,'')] + (months(l) if l in sections else ['']*12)
       for l in sorted(set(sections).union(countries.values(),overrides.values())) if l))

def labels():
    for lang in sections:
        loc = Locale.parse({'no':'nb', 'pnb':'pa_Arab'}.get(lang, lang))
        for code in countries:
            yield code,lang,loc.territories.get(code,en.territories[code])
write('labels','country language label',labels())
