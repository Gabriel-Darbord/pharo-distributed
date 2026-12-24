"
I compare the largest of some sizes with the one in the middle, when they stand in their order. One partition that is much larger than the others keeps one worker busy while the others wait, and more workers do not help.

	(DsSkew of: #( 10 11 90 9 )) ratio ""9.0""
"
Class {
	#name : 'DsSkew',
	#superclass : 'Object',
	#instVars : [
		'largest',
		'middle',
		'count'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsSkew class >> of: aCollection [
	"The elements are numbers."

	^ self new
		  setSizes: aCollection;
		  yourself
]

{ #category : 'text' }
DsSkew class >> textOfRatio: aNumberOrNil [

	^ aNumberOrNil ifNil: [ '-' ] ifNotNil: [ aNumberOrNil printShowingDecimalPlaces: 1 ]
]

{ #category : 'testing' }
DsSkew >> isLarge [
	"Whether the largest one stands out so much that it is worth a look."

	^ count > 2 and: [ largest >= (middle * 3) and: [ largest > 0 ] ]
]

{ #category : 'accessing' }
DsSkew >> largest [

	^ largest
]

{ #category : 'accessing' }
DsSkew >> middle [

	^ middle
]

{ #category : 'accessing' }
DsSkew >> ratio [
	"How many times the largest one is as large as the middle one, or nil when there is nothing to compare."

	^ (count < 2 or: [ largest = 0 ]) ifFalse: [ (largest / (middle max: 1)) asFloat ]
]

{ #category : 'initialization' }
DsSkew >> setSizes: aCollection [

	| sorted |
	sorted := aCollection asArray sorted.
	count := sorted size.
	largest := sorted ifEmpty: [ 0 ] ifNotEmpty: [ sorted last ].
	middle := sorted ifEmpty: [ 0 ] ifNotEmpty: [ sorted at: count + 1 // 2 ]
]

{ #category : 'printing' }
DsSkew >> text [

	^ self class textOfRatio: self ratio
]
