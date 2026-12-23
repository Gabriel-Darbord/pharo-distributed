"
I collect the bytes that Fuel writes.

	stream := DsByteStream on: (ByteArray new: 1000).
	stream nextBytesPutAll: 'Hello'.
	stream contents

I am here for Pharo 15, where Fuel fails to write a long string or byte array to a WriteStream: see pharo-project/pharo#20673. When all versions of Pharo 15 have that correction, #streamContents: does the same.
"
Class {
	#name : 'DsByteStream',
	#superclass : 'WriteStream',
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'writing' }
DsByteStream >> nextBytesPutAll: aCollection [
	"The collection may be a string of bytes."

	| end |
	end := position + aCollection size.
	end > writeLimit ifTrue: [ self growTo: end + 10 ].
	collection
		replaceFrom: position + 1
		to: end
		with: aCollection
		startingAt: 1.
	position := end.
	^ aCollection
]
