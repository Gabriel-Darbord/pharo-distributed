"
I measure what the design of the library depends on: how long a worker takes to start, its memory, and what it costs to send objects, by size. I answer a report in Markdown.

	DsMeasure new report

It takes about a minute, writes in the temporary directory, and removes what it wrote. `docs/measurements.md` holds one report and what was decided from it.
"
Class {
	#name : 'DsMeasure',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'stream'
	],
	#category : 'Distributed-Benchmarks',
	#package : 'Distributed-Benchmarks'
}

{ #category : 'workers' }
DsMeasure >> acceptFrom: aListener [

	^ DsConnection on: (aListener waitForAcceptFor: 20 ifClosed: [ nil ] ifTimedOut: [ nil ])
]

{ #category : 'workers' }
DsMeasure >> connect [

	^ DsConnection to: NetNameResolver loopBackAddress port: Smalltalk arguments first asInteger timeout: 10
]

{ #category : 'private' }
DsMeasure >> medianOf: count runs: aBlock [
	"Answer milliseconds, printed with one decimal."

	Smalltalk garbageCollect.
	^ ((1 to: count) collect: [ :each | self millisecondsToRun: aBlock ]) median printShowingDecimalPlaces: 1
]

{ #category : 'private' }
DsMeasure >> megabytes: anInteger [

	^ (anInteger / 1024 / 1024) asInteger
]

{ #category : 'private' }
DsMeasure >> millisecondsToRun: aBlock [

	| start |
	start := Time microsecondClockValue.
	aBlock value.
	^ Time microsecondClockValue - start / 1000.0
]

{ #category : 'reporting' }
DsMeasure >> report [

	directory := FileLocator temp / ('distributed-measure-' , DsLibC uniqueInstance processId printString).
	directory ensureCreateDirectory.
	^ [
		  String streamContents: [ :aStream |
				  stream := aStream.
				  self
					  reportMachine;
					  reportStart;
					  reportObjects ] ] ensure: [ directory ensureDeleteAll ]
]

{ #category : 'reporting' }
DsMeasure >> reportMachine [

	stream
		nextPutAll: 'Pharo ';
		print: SystemVersion current major;
		nextPutAll: ' on ';
		nextPutAll: OSPlatform current platformFamily asString;
		nextPutAll: ', image of ';
		print: (self megabytes: Smalltalk vm memorySize);
		nextPutAll: ' MB in memory';
		lf;
		lf
]

{ #category : 'reporting' }
DsMeasure >> reportObjects [

	self row:
		#( 'Objects' 'count' 'bytes with Fuel' 'Fuel writes, ms' 'Fuel reads, ms' 'by columns writes, ms' 'by columns reads, ms'
		   'socket, ms' 'file, ms' ).
	self row: #( '---' '---:' '---:' '---:' '---:' '---:' '---:' '---:' '---:' ).
	self withListenerDo: [ :listener |
			self start: directory / 'copy.image' connectedTo: listener do: [ :connection :process |
					self samples do: [ :sample |
							#( 100 1000 10000 100000 1000000 ) do: [ :count |
									self
										reportSample: sample key
										count: count
										objects: (sample value value: count)
										over: connection ] ] ] ]
]

{ #category : 'reporting' }
DsMeasure >> reportSample: aName count: count objects: objects over: aConnection [
	"The socket carries the bytes to the worker and back; the file is written and read. Both are thus two trips."

	| bytes records file runs |
	runs := count > 100000
		        ifTrue: [ 3 ]
		        ifFalse: [ 7 ].
	bytes := FLSerializer serializeToByteArray: objects.
	records := DsRecordWriter bytesOf: objects.
	file := directory / 'objects.fuel'.
	self row: {
			aName.
			count printString.
			bytes size printString.
			(self medianOf: runs runs: [ FLSerializer serializeToByteArray: objects ]).
			(self medianOf: runs runs: [ FLMaterializer materializeFromByteArray: bytes ]).
			(self medianOf: runs runs: [ DsRecordWriter bytesOf: objects ]).
			(self medianOf: runs runs: [ DsRecordReader recordsFrom: records ]).
			(self medianOf: runs runs: [
					 [
						 [ aConnection send: #data id: 1 bytes: bytes ]
							 on: ConnectionClosed
							 do: [ :error | "The reader says it" ] ] fork.
					 aConnection nextFrame ]).
			(self medianOf: runs runs: [
					 file ensureDelete.
					 file binaryWriteStreamDo: [ :out | out nextPutAll: bytes ].
					 file binaryReadStreamDo: [ :in | in upToEnd ] ]) }
]

{ #category : 'reporting' }
DsMeasure >> reportStart [

	| image writing starting memory |
	image := directory / 'copy.image'.
	writing := self medianOf: 5 runs: [ self writeCopyTo: image ].
	memory := OrderedCollection new.
	starting := ((1 to: 5) collect: [ :each | self startCopy: image reportingMemoryTo: memory ]) median printShowingDecimalPlaces: 1.
	self row: #( 'Start of a worker' '' ).
	self row: #( '---' '---:' ).
	self row: {
			'write the copy of the image'.
			(writing , ' ms') }.
	self row: {
			'size of the copy'.
			((self megabytes: image size) printString , ' MB') }.
	self row: {
			'start a worker until it is connected'.
			(starting , ' ms') }.
	self row: {
			'memory of a worker that has done nothing'.
			((self megabytes: memory median) printString , ' MB') }.
	stream lf
]

{ #category : 'private' }
DsMeasure >> row: aCollection [

	stream nextPutAll: '| '.
	aCollection do: [ :each | stream nextPutAll: each ] separatedBy: [ stream nextPutAll: ' | ' ].
	stream
		nextPutAll: ' |';
		lf
]

{ #category : 'private' }
DsMeasure >> samples [

	^ {
		  ('integers' -> [ :count | (1 to: count) collect: [ :each | each * 7919 \\ 1000003 ] ]).
		  ('strings of 10 characters' -> [ :count | (1 to: count) collect: [ :each | each printPaddedWith: $0 to: 10 ] ]).
		  ('associations string -> integer' -> [ :count | (1 to: count) collect: [ :each | (each printPaddedWith: $0 to: 10) -> each ] ]) }
]

{ #category : 'workers' }
DsMeasure >> start: anImageFile connectedTo: aListener do: aBlock [

	| process connection |
	process := DsProcess
		           startImage: anImageFile
		           memory: 1024 * 1024 * 1024
		           arguments: {
				           'measure'.
				           aListener localPort printString }
		           log: directory / 'copy.log'.
	^ [
		  | other |
		  other := self acceptFrom: aListener.
		  connection := (self acceptFrom: aListener) sendingOn: other.
		  aBlock value: connection value: process ] ensure: [
			  connection ifNotNil: [ connection close ].
			  process kill ]
]

{ #category : 'workers' }
DsMeasure >> startCopy: anImageFile reportingMemoryTo: aCollection [
	"Answer the milliseconds until the worker is connected."

	^ self withListenerDo: [ :listener |
			  | begin |
			  begin := Time microsecondClockValue.
			  self start: anImageFile connectedTo: listener do: [ :connection :process |
					  | end |
					  end := Time microsecondClockValue.
					  aCollection add: process residentMemory.
					  end - begin / 1000.0 ] ]
]

{ #category : 'workers' }
DsMeasure >> withListenerDo: aBlock [

	| listener |
	listener := Socket newTCP.
	^ [
		  listener listenOn: 0 backlogSize: 4 interface: NetNameResolver loopBackAddress.
		  aBlock value: listener ] ensure: [ listener closeAndDestroy ]
]

{ #category : 'workers' }
DsMeasure >> writeCopyTo: anImageFile [
	"The copy sends back every frame it gets."

	anImageFile ensureDelete.
	(DsImageCopy to: anImageFile onStart: [
			 | connection frame |
			 connection := self connect sendingOn: self connect.
			 [ (frame := connection nextFrame) kind = #quit ] whileFalse: [ connection send: frame kind id: frame id bytes: frame bytes ] ])
		write
]
