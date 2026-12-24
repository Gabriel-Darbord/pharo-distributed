"
I test that a DsKeyTable finds what a Dictionary finds.
"
Class {
	#name : 'DsKeyTableTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
DsKeyTableTest >> count: aCollection [
	"Answer a table with how often each element comes."

	| table |
	table := DsKeyTable new.
	aCollection do: [ :each |
		(table pairAt: each) ifNil: [ table addMissing: each -> 1 ] ifNotNil: [ :pair | pair value: pair value + 1 ] ].
	^ table
]

{ #category : 'tests' }
DsKeyTableTest >> testCountsAsADictionaryDoes [

	| random keys table expected |
	random := Random seed: 53.
	keys := (1 to: 5000) collect: [ :each | random nextInteger: 1000 ].
	keys := keys , (keys collect: [ :each | each printString ]) , (keys collect: [ :each | each / 7 ]) , (keys collect: [ :each |
			         {
				         each.
				         nil } ]).
	expected := keys asBag.
	table := self count: keys.
	self assert: table size equals: expected asSet size.
	table do: [ :each | self assert: each value equals: (expected occurrencesOf: each key) ]
]

{ #category : 'tests' }
DsKeyTableTest >> testGivesInTheOrderOfAdding [

	| table given |
	table := self count: (1000 to: 1 by: -1).
	given := OrderedCollection new.
	table do: [ :each | given add: each key ].
	self assert: given asArray equals: (1000 to: 1 by: -1) asArray
]

{ #category : 'tests' }
DsKeyTableTest >> testKeysInTheOrderOfAnotherTable [
	"A table that is filled with what another one gives must stay as fast."

	| table other |
	table := self count: (1 to: 200000).
	other := DsKeyTable new.
	self should: [ table do: [ :each | (other pairAt: each key) ifNil: [ other addMissing: each ] ] ] notTakeMoreThan: 10 seconds.
	self assert: other size equals: 200000
]

{ #category : 'tests' }
DsKeyTableTest >> testNilIsAKey [

	| table |
	table := DsKeyTable new.
	self assert: (table pairAt: nil) isNil.
	table := self count: #( nil 3 nil ).
	self assert: table size equals: 2.
	self assert: (table pairAt: nil) value equals: 2
]

{ #category : 'tests' }
DsKeyTableTest >> testSameHash [
	"Each of these numbers has the same hash."

	| keys table |
	keys := (1 to: 100) collect: [ :each | each bitShift: 40 ].
	table := self count: keys , keys.
	self assert: table size equals: 100.
	keys do: [ :each | self assert: (table pairAt: each) value equals: 2 ]
]
