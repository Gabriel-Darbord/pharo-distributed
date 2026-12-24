"
I test how the largest of some sizes is compared with the others.
"
Class {
	#name : 'DsSkewTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'tests' }
DsSkewTest >> testAllInOneOfThem [

	self assert: (DsSkew of: #( 0 0 70 0 )) ratio equals: 70.0.
	self assert: (DsSkew of: #( 0 0 70 0 )) isLarge
]

{ #category : 'tests' }
DsSkewTest >> testEvenSizes [

	| skew |
	skew := DsSkew of: #( 11 10 9 10 ).
	self assert: skew ratio equals: 1.1.
	self assert: skew text equals: '1.1'.
	self deny: skew isLarge
]

{ #category : 'tests' }
DsSkewTest >> testNothingToCompare [

	#( #(  ) #( 5 ) #( 0 0 0 ) ) do: [ :each |
			self assert: (DsSkew of: each) ratio isNil.
			self assert: (DsSkew of: each) text equals: '-'.
			self deny: (DsSkew of: each) isLarge ]
]

{ #category : 'tests' }
DsSkewTest >> testOneLargeSize [

	| skew |
	skew := DsSkew of: #( 10 90 9 11 ).
	self assert: skew largest equals: 90.
	self assert: skew middle equals: 10.
	self assert: skew ratio equals: 9.0.
	self assert: skew isLarge
]
