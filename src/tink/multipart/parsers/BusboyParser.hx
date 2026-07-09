package tink.multipart.parsers;

import tink.multipart.Parser;
import tink.multipart.Parsed;
import tink.streams.RealStream;
import tink.streams.Stream;
import tink.http.StructuredBody;

using tink.io.Sink;
using tink.io.Source;
using tink.CoreApi;

@:require(nodejs)
class BusboyParser implements Parser {
	var contentType:String;
	
	public function new(contentType) {
		this.contentType = contentType;
	}
	
	public function parse(source:IdealSource):RealStream<Parsed> {
		var trigger = Signal.trigger();
		var result = new SignalStream(trigger);
		var pendingFiles = 0;
		var finished = false;
		
		function tryEnd() {
			if (finished && pendingFiles == 0)
				trigger.trigger(End);
		}
		
		try {
			var busboy = new Busboy({headers: {'content-type': contentType}}); // busboy is only interested in the content-type header
			busboy.on('file', function(fieldname, file, filename, encoding, mimetype) {
				pendingFiles++;
				Source.ofNodeStream('File part: $filename', file).all() // HACK: needa comsume the file otherwise busboy wont fire the 'finish' event
					.handle(function(o) switch o {
						case Success(bytes):
							trigger.trigger(Data(new Named(fieldname, File(UploadedFile.ofBlob(filename, mimetype, bytes)))));
							pendingFiles--;
							tryEnd();
						case Failure(e):
							trigger.trigger(Fail(e));
							pendingFiles--;
							tryEnd();
					});
			});
			busboy.on('field', function(fieldname, val, fieldnameTruncated, valTruncated, encoding, mimetype) {
				trigger.trigger(Data(new Named(fieldname, Value(val))));
			});
			busboy.on('finish', function() {
				finished = true;
				tryEnd();
			});
			busboy.on('error', function(e:js.lib.Error) trigger.trigger(Fail(Error.withData(e.message, e))));
			
			source.pipeTo(Sink.ofNodeStream('Busboy', busboy)).handle(function(o) switch o {
				case AllWritten: // ok
				case SinkEnded(_): trigger.trigger(Fail(new Error('Sink Ended')));
				case SinkFailed(e, _): trigger.trigger(Fail(e));
			});
		} catch(e:Dynamic) {
			// busboy's constructor may throw js.Error
			trigger.trigger(Fail(new Error(500, e.name + ': ' + e.message)));
		}
		return result;
	}
}

@:jsRequire('busboy')
extern class Busboy extends js.node.stream.Writable<Busboy> {
	function new(options:{headers:Dynamic<String>}); // TODO: more options?
}
