package;

import tink.multipart.Parser;
import tink.multipart.Parsed;
import tink.multipart.Multipart;
import tink.multipart.Part;
import tink.multipart.parsers.*;
import tink.http.StructuredBody;
import tink.unit.*;
import tink.streams.Stream;

using tink.io.Source;
using tink.CoreApi;

@:asserts
@:allow(tink.unit)
class ParserTest {
	var body:String;

	public function new() {
		body = '------------287032381131322\r\nContent-Disposition: form-data; name="datafile1"; filename="r.gif"\r\nContent-Type: image/gif\r\n\r\nGIF87a.............,...........D..;\r\n------------287032381131322\r\nContent-Disposition: form-data; name="datafile2"; filename="g.gif"\r\nContent-Type: image/gif\r\n\r\nGIF87a.............,...........D..;\r\n------------287032381131322\r\nContent-Disposition: form-data; name="datafile3"; filename="b.gif"\r\nContent-Type: image/gif\r\n\r\nGIF87a.............,...........D..;\r\n------------287032381131322--';
	}

	#if hxnodejs
	@:describe('Test Busboy parser - files')
	@:variant(this.body)
	@:variant(this.body + '\r\n')
	@:variant(this.body + '\r\nrubbish')
	public function busboyFiles(body:String) {
		var parser = new BusboyParser('multipart/form-data; boundary=----------287032381131322');
		return parseWith(parser, body, 'datafile1:r.gif-image/gif,datafile2:g.gif-image/gif,datafile3:b.gif-image/gif', asserts);
	}

	@:describe('Test Busboy parser - value fields')
	@:variant('base')
	@:variant('+crlf')
	@:variant('+rubbish')
	public function busboyValue(variant:String) {
		return parseBuilt(new Multipart(null, [Part.value('field1', 'hello')]), variant,
			(m, body) -> new BusboyParser(m.getContentTypeHeader('form-data').value), 'field1:hello', asserts);
	}

	@:describe('Test Busboy parser - mixed parts')
	@:variant('base')
	@:variant('+crlf')
	@:variant('+rubbish')
	public function busboyMixed(variant:String) {
		return parseBuilt(new Multipart(null, [
			Part.value('field1', 'hello'),
			Part.file('upload', 'test.gif', 'image/gif', 'GIF87a.............,...........D..;'),
		]), variant,
			(m, body) -> new BusboyParser(m.getContentTypeHeader('form-data').value), 'field1:hello,upload:test.gif-image/gif', asserts);
	}
	#end

	@:describe('Test Tink parser - files')
	@:variant(this.body)
	@:variant(this.body + '\r\n')
	@:variant(this.body + '\r\nrubbish')
	public function tinkParserFiles(body:String) {
		var parser = new TinkParser('----------287032381131322');
		return parseWith(parser, body, 'datafile1:r.gif-image/gif,datafile2:g.gif-image/gif,datafile3:b.gif-image/gif', asserts);
	}

	@:describe('Test Tink parser - value fields')
	@:variant('base')
	@:variant('+crlf')
	@:variant('+rubbish')
	public function tinkParserValue(variant:String) {
		return parseBuilt(new Multipart(null, [Part.value('field1', 'hello')]), variant, (m, body) -> new TinkParser(m.boundary), 'field1:hello', asserts);
	}

	@:describe('Test Tink parser - mixed parts')
	@:variant('base')
	@:variant('+crlf')
	@:variant('+rubbish')
	public function tinkParserMixed(variant:String) {
		return parseBuilt(new Multipart(null, [
			Part.value('field1', 'hello'),
			Part.file('upload', 'test.gif', 'image/gif', 'GIF87a.............,...........D..;'),
		]), variant, (m, body) -> new TinkParser(m.boundary),
			'field1:hello,upload:test.gif-image/gif', asserts);
	}

	function parseBuilt(m:Multipart, variant:String, makeParser:Multipart->String->Parser, expected:String, asserts:AssertionBuffer) {
		return m.toIdealSource().all().flatMap((chunk) -> {
			var body = chunk.toString();
			body = switch variant {
				case '+crlf': body + '\r\n';
				case '+rubbish': body + '\r\nrubbish';
				default: body;
			}
			parseWith(makeParser(m, body), body, expected, asserts);
		});
	}

	function parseWith(parser:Parser, body:String, expected:String, asserts:AssertionBuffer) {
		var result = [];
		return parser.parse(body).forEach((o:Parsed) -> {
			switch o.value {
				case Value(v):
					result.push(o.name + ':$v');
				case File(f):
					result.push(o.name + ':${f.fileName}-${f.mimeType}');
			}
			Resume;
		}).map(o -> {
			asserts.assert(o == Depleted);
			asserts.assert(result.join(',') == expected);
			asserts.done();
		});
	}
}
