"
I test that what DsSerializer writes, by columns or with Fuel, is read as it was.
"
Class {
	#name : 'DsSerializerTest',
	#superclass : 'TestCase',
	#instVars : [
		'readers',
		'mostReaders'
	],
	#category : 'Distributed-Tests-Sending',
	#package : 'Distributed-Tests',
	#tag : 'Sending'
}

{ #category : 'private' }
DsSerializerTest >> assertComesBack: anObject [

	| copy |
	copy := self copyOf: anObject.
	self assert: copy equals: anObject.
	self assert: copy class equals: anObject class.
	^ copy
]

{ #category : 'private' }
DsSerializerTest >> copyOf: anObject [

	^ DsSerializer objectFrom: (DsSerializer bytesOf: anObject)
]

{ #category : 'private' }
DsSerializerTest >> sourceNode [
	"I stand for a block here, and count the processes that ask for its source at once."

	readers := readers + 1.
	mostReaders := mostReaders max: readers.
	2 milliSeconds wait.
	readers := readers - 1
]

{ #category : 'tests' }
DsSerializerTest >> testBlockInsideOfAnObject [

	| copy |
	copy := self copyOf: { [ :each | each + 1 ] }.
	self assert: (copy first value: 2) equals: 3.
	self should: [ DsSerializer bytesOf: { [ self ] } ] raise: DsNotSendable
]

{ #category : 'tests' }
DsSerializerTest >> testColumnsWithNils [

	self assertComesBack: #( nil nil ).
	self assertComesBack: #( 1 nil 3 ).
	self assertComesBack: #( nil 'a' nil ).
	self assertComesBack: {
			nil.
			(1 -> nil).
			(nil -> 2) }
]

{ #category : 'tests' }
DsSerializerTest >> testDatesAndBooleans [

	self assertComesBack: {
			(Date year: 1998 month: 12 day: 1).
			(Date year: 1900 month: 2 day: 28) }.
	self assertComesBack: { true. false. true }
]

{ #category : 'tests' }
DsSerializerTest >> testDeepNesting [

	| nested |
	nested := 1.
	20 timesRepeat: [ nested := { nested } ].
	self assertComesBack: nested
]

{ #category : 'tests' }
DsSerializerTest >> testEmptyArray [

	self assertComesBack: #(  )
]

{ #category : 'tests' }
DsSerializerTest >> testFloats [

	self assertComesBack: {
			1.5.
			-0.0.
			Float infinity.
			Float fmin.
			Float fmax.
			1.0e300 }.
	self assert: (self copyOf: { Float nan }) first isNaN
]

{ #category : 'tests' }
DsSerializerTest >> testIntegersOfEachWidth [

	#( 0 1 127 128 32767 32768 2147483647 2147483648 ) do: [ :each |
			self assertComesBack: {
					each.
					each negated.
					(each negated - 1) } ].
	self assertComesBack: {
			SmallInteger maxVal.
			SmallInteger minVal }
]

{ #category : 'tests' }
DsSerializerTest >> testLargeIntegers [

	self assertComesBack: {
			(1 << 100).
			(1 << 100) negated.
			3 }
]

{ #category : 'tests' }
DsSerializerTest >> testLongStringAndBytes [

	{
		(String new: 100000 withAll: $a).
		(ByteArray new: 100000 withAll: 7) } do: [ :each |
		self assert: (DsSerializer objectFrom: (DsSerializer bytesOf: each -> each)) equals: each -> each ]
]

{ #category : 'tests' }
DsSerializerTest >> testMixedKinds [

	self assertComesBack: {
			1.
			'one'.
			2.5.
			nil.
			true.
			(1 -> 2).
			(3 / 4).
			$c }
]

{ #category : 'tests' }
DsSerializerTest >> testOneProcessAtATimeReadsTheSourceOfABlock [
	"The blocks of a method share a syntax tree, which the compiler completes at the first question. Two processes that asked at once got errors of the compiler."

	| done |
	readers := mostReaders := 0.
	done := Semaphore new.
	5 timesRepeat: [
			[
				DsBlockCheck sourceNodeOf: self.
				done signal ] fork ].
	5 timesRepeat: [ self deny: (done waitTimeoutSeconds: 10) ].
	self assert: mostReaders equals: 1
]

{ #category : 'tests' }
DsSerializerTest >> testOpenFileIsRefused [

	self
		should: [ DsSerializer bytesOf: { Semaphore new } ]
		raise: DsNotSendable
		whoseDescriptionIncludes: 'semaphore'
		description: 'The error names the reason'
]

{ #category : 'tests' }
DsSerializerTest >> testOtherObjects [

	self assertComesBack: 42.
	self assertComesBack: nil.
	self assertComesBack: (OrderedCollection with: 1 with: 'two').
	self assertComesBack: (Set with: 3 with: 4).
	self assertComesBack: 3 @ 4
]

{ #category : 'tests' }
DsSerializerTest >> testPairsAndRows [

	self assertComesBack: {
			('a' -> 1).
			('b' -> 2) }.
	self assertComesBack: #( #( 1 'a' 2.5 ) #( 2 'b' nil ) ).
	self assertComesBack: #( #(  ) #( 1 ) #( 1 2 3 ) ).
	self assertComesBack: #( #(  ) #(  ) ).
	self assertComesBack: {
			('a' -> #( 1 2 )).
			('b' -> #( 3 4 )) }
]

{ #category : 'tests' }
DsSerializerTest >> testStrings [

	| wide |
	wide := String with: (Character value: 955) with: $a.
	self assertComesBack: #( '' 'one' 'one' 'two' '' ).
	self assertComesBack: {
			'one'.
			wide }.
	self assertComesBack: #( #one #two #one ).
	self assertComesBack: #( #one 'one' )
]

{ #category : 'tests' }
DsSerializerTest >> testSubclassOfAKindKeepsItsClass [
	"A column holds the objects of exactly one class."

	self assertComesBack: { (OrderedCollection with: 1) }.
	self assert: (self copyOf: { DsSerializerTest }) first equals: DsSerializerTest
]
