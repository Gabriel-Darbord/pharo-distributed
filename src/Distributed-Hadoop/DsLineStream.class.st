"
I give the lines of a binary stream one after the other, decoded from UTF-8. I ask only that the stream answers how many bytes it could read, so I also read the standard input, which has no size.

	(DsLineStream on: Stdio stdin) do: [ :line | Transcript show: line; cr ]
"
Class {
	#name : 'DsLineStream',
	#superclass : 'Stream',
	#instVars : [
		'stream',
		'buffer',
		'position',
		'isEnded'
	],
	#category : 'Distributed-Hadoop-Streaming',
	#package : 'Distributed-Hadoop',
	#tag : 'Streaming'
}

{ #category : 'instance creation' }
DsLineStream class >> on: aBinaryStream [

	^ self basicNew
		  setStream: aBinaryStream;
		  yourself
]

{ #category : 'testing' }
DsLineStream >> atEnd [

	[ position > buffer size and: [ isEnded not ] ] whileTrue: [ self readMore ].
	^ position > buffer size
]

{ #category : 'accessing' }
DsLineStream >> blockSize [

	^ 64 * 1024
]

{ #category : 'accessing' }
DsLineStream >> next [
	"Answer the next line, or nil when there is none."

	| end line |
	self atEnd ifTrue: [ ^ nil ].
	[ (end := buffer indexOf: 10 startingAt: position) = 0 and: [ isEnded not ] ] whileTrue: [ self readMore ].
	end = 0 ifTrue: [ end := buffer size + 1 ].
	line := buffer copyFrom: position to: end - 1.
	position := end + 1.
	^ line utf8Decoded
]

{ #category : 'private' }
DsLineStream >> readMore [
	"Keep what is not given yet. Read more at once in a long line, so that it is not copied too often."

	| rest more count |
	rest := buffer copyFrom: position to: buffer size.
	more := ByteArray new: (self blockSize max: rest size).
	count := stream readInto: more startingAt: 1 count: more size.
	count = 0 ifTrue: [ isEnded := true ].
	buffer := rest , (more first: count).
	position := 1
]

{ #category : 'initialization' }
DsLineStream >> setStream: aBinaryStream [

	stream := aBinaryStream.
	buffer := #[  ].
	position := 1.
	isEnded := false
]

{ #category : 'accessing' }
DsLineStream >> upToEnd [

	| lines |
	lines := OrderedCollection new.
	self do: [ :line | lines add: line ].
	^ lines
]
