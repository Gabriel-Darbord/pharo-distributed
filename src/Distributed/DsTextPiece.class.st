"
I give the lines that begin in a range of a file, without reading the rest of it. A line that begins in the range and ends after it is mine; the end of a line that began before the range belongs to the piece before me. So each line is given once, wherever the file is cut.

	(DsTextPiece path: '/etc/hosts' from: 0 to: 100) do: [ :line | Transcript show: line; cr ]
"
Class {
	#name : 'DsTextPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'path',
		'start',
		'stop',
		'encoding',
		'skipsFirstLine'
	],
	#classVars : [
		'NotAscii'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'accessing' }
DsTextPiece class >> byteOrderMark [
	"Some programs begin a UTF-8 file with it. It is no part of the first line."

	^ #[ 239 187 191 ] asString
]

{ #category : 'accessing' }
DsTextPiece class >> notAscii [
	"The characters that a primitive looks for, to know whether a line must be decoded."

	^ NotAscii ifNil: [
			  NotAscii := ByteArray new: 256.
			  NotAscii from: 129 to: 256 put: 1.
			  NotAscii ]
]

{ #category : 'instance creation' }
DsTextPiece class >> path: aString from: start to: stop [
	"The lines that begin at one of the bytes from start to stop - 1, where the first byte of the file is 0."

	^ self new
		  setPath: aString from: start to: stop;
		  yourself
]

{ #category : 'accessing' }
DsTextPiece >> blockSize [
	"How many bytes are read at once. A larger block goes to the old space at once, which makes the collection of garbage slow."

	^ 128 * 1024
]

{ #category : 'enumerating' }
DsTextPiece >> do: aBlock [

	| stream |
	[
		DsRun open: [ stream := path asFileReference binaryReadStream ].
		self linesOf: stream do: aBlock ] ensure: [ stream ifNotNil: [ stream close ] ]
]

{ #category : 'accessing' }
DsTextPiece >> encoding: aString [
	"The name of an encoding where the byte 10 is always the end of a line, or nil for UTF-8."

	encoding := aString
]

{ #category : 'accessing' }
DsTextPiece >> label [

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: path displayString;
				  nextPutAll: ' from byte ';
				  print: start ]
]

{ #category : 'private' }
DsTextPiece >> lineFrom: aByteString [
	"Answer the text of a line that has been read as bytes."

	| text |
	text := aByteString.
	(text isNotEmpty and: [ text last = Character cr ]) ifTrue: [ text := text allButLast ].
	encoding ifNotNil: [ ^ text asByteArray decodeWith: encoding ].
	^ (ByteString findFirstInString: text inSet: self class notAscii startingAt: 1) = 0
		  ifTrue: [ text ]
		  ifFalse: [ text asByteArray utf8Decoded ]
]

{ #category : 'private' }
DsTextPiece >> linesOf: aStream do: aBlock [
	"Begin one byte early: the first end of line that is there or later comes just before my first line."

	| text offset skips |
	offset := start - 1 max: 0.
	skips := start > 0 or: [ skipsFirstLine ].
	aStream position: offset.
	text := ''.
	[ aStream atEnd ] whileFalse: [
			| from to |
			text := text , (aStream next: self blockSize) asString.
			(offset = 0 and: [ text beginsWith: self class byteOrderMark ]) ifTrue: [
					text := text allButFirst: 3.
					offset := 3 ].
			from := 1.
			[ (to := text indexOf: Character lf startingAt: from) > 0 ] whileTrue: [
					skips
						ifTrue: [ skips := false ]
						ifFalse: [
								offset + from - 1 < stop ifFalse: [ ^ self ].
								aBlock value: (self lineFrom: (text copyFrom: from to: to - 1)) ].
					from := to + 1 ].
			text := text copyFrom: from to: text size.
			offset := offset + from - 1 ].
	(skips or: [ text isEmpty or: [ offset >= stop ] ]) ifFalse: [ aBlock value: (self lineFrom: text) ]
]

{ #category : 'initialization' }
DsTextPiece >> setPath: aString from: anInteger to: anotherInteger [

	path := aString.
	start := anInteger.
	stop := anotherInteger.
	skipsFirstLine := false
]

{ #category : 'accessing' }
DsTextPiece >> skipsFirstLine: aBoolean [
	"Whether the first line of the file is no line of data. It matters to the piece that begins the file only."

	skipsFirstLine := aBoolean
]
