"
I read the lines that Hadoop gives to a reducer: a key, a tab and a value, with the lines of one key together. I am the stream of the values of one key, then of the next one, so that a key may have more values than the memory can hold.

	values := DsKeyValues on: lines.
	[ values nextKey ] whileTrue: [
		values do: [ :value | Transcript show: values key; tab; show: value; cr ] ]
"
Class {
	#name : 'DsKeyValues',
	#superclass : 'Stream',
	#instVars : [
		'lines',
		'key',
		'ahead'
	],
	#category : 'Distributed-Hadoop-Streaming',
	#package : 'Distributed-Hadoop',
	#tag : 'Streaming'
}

{ #category : 'instance creation' }
DsKeyValues class >> on: aStreamOfLines [

	^ self basicNew
		  setLines: aStreamOfLines;
		  yourself
]

{ #category : 'testing' }
DsKeyValues >> atEnd [
	"Whether the key has no other value."

	^ ahead isNil or: [ ahead key ~= key ]
]

{ #category : 'accessing' }
DsKeyValues >> key [

	^ key
]

{ #category : 'accessing' }
DsKeyValues >> next [

	| value |
	self atEnd ifTrue: [ ^ nil ].
	value := ahead value.
	self readAhead.
	^ value
]

{ #category : 'accessing' }
DsKeyValues >> nextKey [
	"Go to the next key, over the values that nobody read. Answer whether there is one."

	[ self atEnd ] whileFalse: [ self readAhead ].
	ahead ifNil: [ ^ false ].
	key := ahead key.
	^ true
]

{ #category : 'private' }
DsKeyValues >> readAhead [
	"A line without a tab is a key with an empty value, as for Hadoop."

	| line end |
	line := lines next ifNil: [ ^ ahead := nil ].
	end := line indexOf: Character tab ifAbsent: [ line size + 1 ].
	ahead := (line first: end - 1) -> (line allButFirst: (end min: line size))
]

{ #category : 'initialization' }
DsKeyValues >> setLines: aStream [

	lines := aStream.
	self readAhead
]
