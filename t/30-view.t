use v5.36;
use Test::More;
use PXDE::Launcher::View;
is(PXDE::Launcher::View::escape(q{<a & "'>{x}}), '&lt;a &amp; &quot;&#39;&gt;&#123;x&#125;', 'untrusted labels escaped');
like(PXDE::Launcher::View->icon_markup('/tmp/a&b.svg'), qr{<svg class="icon" src="/tmp/a&amp;b.svg"/>}, 'SVG uses native SVG tag');
like(PXDE::Launcher::View->icon_markup('/tmp/a.png'), qr{<img }, 'PNG uses image tag');
like(PXDE::Launcher::View->icon_markup(undef), qr/fallback/, 'missing icon placeholder');
ok(-f PXDE::Launcher::View->document_path, 'installed document is present');
done_testing;
