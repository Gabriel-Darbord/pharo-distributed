"
I give the elements of several sorted runs in order. The runs are in a heap: the one whose element comes next is at the top. Of equal elements, those of the first run come first.
"
Class {
	#name : 'DsMerge',
	#superclass : 'Object',
	#instVars : [
		'order',
		'cursors'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsMerge class >> of: cursors order: anOrder [

	^ self new
		  setCursors: cursors order: anOrder;
		  yourself
]

{ #category : 'enumerating' }
DsMerge >> do: aBlock [

	cursors := (cursors select: [ :each | each start ]) asOrderedCollection.
	cursors size // 2 to: 1 by: -1 do: [ :index | self sink: index ].
	[ cursors isEmpty ] whileFalse: [
			aBlock value: cursors first current.
			cursors first advance ifFalse: [
					cursors at: 1 put: cursors last.
					cursors removeLast ].
			self sink: 1 ]
]

{ #category : 'private' }
DsMerge >> is: aCursor before: anotherCursor [

	| one other |
	one := aCursor current.
	other := anotherCursor current.
	^ aCursor number < anotherCursor number
		  ifTrue: [ order is: one before: other ]
		  ifFalse: [ (order is: other before: one) not ]
]

{ #category : 'initialization' }
DsMerge >> setCursors: aCollection order: anOrder [

	cursors := aCollection.
	order := anOrder
]

{ #category : 'private' }
DsMerge >> sink: anInteger [
	"Move the cursor at this place down the heap until those below it come after it."

	| place cursor size |
	size := cursors size.
	place := anInteger.
	size < (place * 2) ifTrue: [ ^ self ].
	cursor := cursors at: place.
	[ place * 2 <= size ] whileTrue: [
			| child |
			child := place * 2.
			(child < size and: [ self is: (cursors at: child + 1) before: (cursors at: child) ]) ifTrue: [ child := child + 1 ].
			(self is: cursor before: (cursors at: child)) ifTrue: [
					cursors at: place put: cursor.
					^ self ].
			cursors at: place put: (cursors at: child).
			place := child ].
	cursors at: place put: cursor
]
